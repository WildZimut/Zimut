# Classes avancées (déc. 2026, V467)

À la manière des seconds métiers de Rappelz : le héros commence avec sa classe de base, choisit une **voie** au niveau 4, puis devient une **classe avancée** au niveau **40**. Chaque voie mène à **deux** classes avancées, soit 40 au total.

## Règles

- **Conditions** : niveau 40 et **Maîtrise** (rang 4) de la voie principale. Tant que le héros a une classe avancée, la voie principale ne peut pas redescendre sous la Maîtrise.
- **3 sorts exclusifs** par classe avancée (niveaux 40, 55, 75), dans `data/sorts.txt`. Ils ne sont débloqués et équipables que par cette classe avancée.
- **5 rangs** (2 · 2 · 3 · 4 · 5 = 16 points), payés avec les **mêmes points de voie**. L'achat automatique remplit la voie principale, puis la classe avancée, puis la voie secondaire.
- **Renforcement de la spécialisation** : la classe avancée ajoute des rendements à ceux de la voie (ex. Paladin : Sagesse +0,15, Défense +0,10).
- **Changements** : premier choix et premier changement gratuits, ensuite 40 or × niveau. Changer de voie principale rend la classe avancée. **Chaque build garde sa classe avancée** : changer de build est gratuit.
- Budget de points au niveau 100 (49) : voie principale complète (30) + classe avancée complète (16) + 3 points ailleurs. Un héros qui préfère l'hybride peut ignorer la classe avancée.

Contenu : `tools/gen_classes_avancees.py` (source unique, régénère `data/classes_avancees.txt`, `data/classes_avancees_rangs.txt`, les sorts, les icônes de base et les traductions), puis `tools/gen_icon_variants.py`. Code : `scripts/Voies.gd`. Test : `tests/test_classes_avancees.gd`. Capture : `tests/shot_avancees.gd`.

## Tank

### ✚ Paladin — voie Rempart, style Protecteur

Protège et soigne : la foi au service du mur. Rendements : Sagesse +0,15, Défense +0,1.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Bouclier béni | 3 | Restaure 60 PV et +20% défense (2 tours; allié) |
| 55 | Jugement du paladin | 3 | 85 dégâts magiques (ignore 30% défense) + -20% dégâts (1 tour) |
| 75 | Aura de dévotion | 3 | +25% résistance et +15% dégâts pour l'équipe (2 tours) |

| Rang | Effet |
|---|---|
| 1 · Éveil | +6 % soins |
| 2 · Technique secrète | *Bouclier béni* : +25 % puissance, +1 portée |
| 3 · Discipline | +5 % défense · +4 % résistance magique |
| 4 · Technique ultime | *Jugement du paladin* : +30 % puissance, +1 portée, -1 PA |
| 5 · Consécration | renaît avec 20 % PV · +8 % soins · *Aura de dévotion* : +35 % puissance |

### ✋ Sentinelle — voie Rempart, style Provocateur

Tient la ligne : provoque, attire et ne cède jamais. Rendements : Vitalité +0,1, Défense +0,1.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Défi collectif | 3 | 30 dégâts à tous les ennemis adjacents + force l'ennemi à attaquer (1 tour) |
| 55 | Mur vivant | 3 | +40% défense et immunité aux effets négatifs (2 tours) |
| 75 | Ancrage | 4 | 95 dégâts + attire de 2 cases + étourdit 1 tour (40%) |

| Rang | Effet |
|---|---|
| 1 · Éveil | +5 % défense |
| 2 · Technique secrète | *Défi collectif* : +25 % puissance |
| 3 · Discipline | +5 % PV · +4 % résistance magique |
| 4 · Technique ultime | *Mur vivant* : +30 % puissance, -1 PA |
| 5 · Consécration | +8 % défense · insensible aux altérations au 1er tour · *Ancrage* : +35 % puissance, +1 portée |

### ⚔ Berserker — voie Briseur, style Colosse

La rage pure : frapper, frapper encore. Rendements : Force +0,15, Agilité +0,05.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Frénésie sanglante | 2 | +35% dégâts et +2 PM (2 tours) |
| 55 | Tourbillon d'acier | 4 | 80 dégâts à tous les ennemis adjacents + saignement (12 dégâts/tour; 2 tours) |
| 75 | Coup fatal | 4 | 150 dégâts + tue si <20% PV |

| Rang | Effet |
|---|---|
| 1 · Éveil | +5 % dégâts physiques |
| 2 · Technique secrète | *Frénésie sanglante* : +25 % puissance |
| 3 · Discipline | +4 % critique · 3 % vol de vie |
| 4 · Technique ultime | *Tourbillon d'acier* : +30 % puissance, -1 PA |
| 5 · Consécration | +8 % dégâts · +4 % critique · *Coup fatal* : +35 % puissance |

### ✸ Fracasseur — voie Briseur, style Provocateur

Brise les rangs : ralentit, désarme et projette. Rendements : Force +0,1, Vitalité +0,1.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Onde de fracas | 3 | 60 dégâts en zone (3x3) + ralentit 1 pm (2 tours) |
| 55 | Brise-armure | 3 | 90 dégâts (ignore 50% défense) + -20% dégâts (2 tours) |
| 75 | Charge du titan | 4 | 110 dégâts + repousse de 3 cases + -20% dégâts (1 tour) |

| Rang | Effet |
|---|---|
| 1 · Éveil | +4 % dégâts physiques · +3 % défense |
| 2 · Technique secrète | *Onde de fracas* : +25 % puissance, +1 portée |
| 3 · Discipline | +5 % PV |
| 4 · Technique ultime | *Brise-armure* : +30 % puissance, -1 PA |
| 5 · Consécration | +6 % dégâts · +6 % défense · *Charge du titan* : +35 % puissance, +1 portée |

## Assassin

### ⚔ Duelliste — voie Lame, style Exécuteur

L'art du duel : un adversaire, un coup parfait. Rendements : Agilité +0,15, Force +0,05.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Botte secrète | 3 | 70 dégâts (critique si dos tourné) + saignement (12 dégâts/tour; 2 tours) |
| 55 | Danse des lames | 3 | 75 dégâts (saute sur 3 ennemis) |
| 75 | Coup de maître | 4 | 140 dégâts + -1 PA (1 tour) (critique si dos tourné) |

| Rang | Effet |
|---|---|
| 1 · Éveil | +4 % critique |
| 2 · Technique secrète | *Botte secrète* : +25 % puissance |
| 3 · Discipline | +5 % dégâts physiques |
| 4 · Technique ultime | *Danse des lames* : +30 % puissance, +1 portée, -1 PA |
| 5 · Consécration | +6 % critique · +5 % dégâts · *Coup de maître* : +35 % puissance |

### ☾ Shinobi — voie Lame, style Ombre

Invisible et insaisissable : frappe et disparaît. Rendements : Agilité +0,1, Sagesse +0,1.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Voile d'ombre | 2 | Invisible et +2 PM (2 tours) |
| 55 | Shuriken | 2 | 50 dégâts (2 cibles) + ralentit 1 pm (1 tour) |
| 75 | Marque fatale | 1 | Critique garanti et +1 PA (1 tour) |

| Rang | Effet |
|---|---|
| 1 · Éveil | +4 % dégâts |
| 2 · Technique secrète | *Voile d'ombre* : +25 % puissance |
| 3 · Discipline | +4 % critique · +4 % PV |
| 4 · Technique ultime | *Shuriken* : +30 % puissance, +1 portée |
| 5 · Consécration | +1 PM · +5 % dégâts · *Marque fatale* : +35 % puissance |

### ⚗ Alchimiste — voie Venin, style Empoisonneur

Fioles et acides : les poisons à grande échelle. Rendements : Sagesse +0,15, Agilité +0,05.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Fiole toxique | 3 | 45 dégâts en zone (3x3) + poison (20 dégâts/tour; 3 tours) |
| 55 | Acide corrosif | 3 | 60 dégâts (ignore 40% défense) + brûle (15 dégâts/tour; 2 tours) |
| 75 | Pandémie | 4 | 40 dégâts/tour (3 tours) à tous les ennemis + ralentit 1 pm |

| Rang | Effet |
|---|---|
| 1 · Éveil | +10 % poisons |
| 2 · Technique secrète | *Fiole toxique* : +25 % puissance, +1 portée |
| 3 · Discipline | +4 % dégâts physiques |
| 4 · Technique ultime | *Acide corrosif* : +30 % puissance, +1 portée, -1 PA |
| 5 · Consécration | +15 % poisons · +5 % dégâts · *Pandémie* : +35 % puissance, +1 portée |

### ☠ Faucheur — voie Venin, style Exécuteur

Paralyse puis achève : la mort lente et sûre. Rendements : Agilité +0,1, Force +0,1.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Lame paralysante | 3 | 55 dégâts + étourdit 1 tour (35%) [Combo poison : bonus 40%] |
| 55 | Toile mortelle | 3 | Immobilise l'ennemi (2 tours) + poison (25 dégâts/tour; 2 tours) |
| 75 | Fauchage | 4 | 120 dégâts + -1 PA (1 tour) [Combo saignement : bonus 60%] |

| Rang | Effet |
|---|---|
| 1 · Éveil | +8 % poisons |
| 2 · Technique secrète | *Lame paralysante* : +25 % puissance |
| 3 · Discipline | +4 % critique |
| 4 · Technique ultime | *Toile mortelle* : +30 % puissance, +1 portée, -1 PA |
| 5 · Consécration | +6 % dégâts · 4 % vol de vie · *Fauchage* : +35 % puissance |

## Chasseur

### ⌖ Sniper — voie Œil de faucon, style Tireur d'élite

Un tir, une cible : la précision absolue. Rendements : Force +0,1, Agilité +0,1.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Tir chargé | 1 | +30% dégâts et critique garanti (prochaine attaque) |
| 55 | Balle perforante | 3 | 95 dégâts (ignore 50% défense) + ralentit 1 pm (1 tour) |
| 75 | Tir mortel | 4 | 150 dégâts + tue si <20% PV |

| Rang | Effet |
|---|---|
| 1 · Éveil | +4 % critique |
| 2 · Technique secrète | *Tir chargé* : +25 % puissance |
| 3 · Discipline | +5 % dégâts physiques |
| 4 · Technique ultime | *Balle perforante* : +30 % puissance, +1 portée, -1 PA |
| 5 · Consécration | +1 portée · +5 % critique · *Tir mortel* : +35 % puissance, +1 portée |

### ✸ Rôdeur — voie Œil de faucon, style Mitrailleur

Pluie de flèches et tirs de barrage sur les groupes. Rendements : Force +0,1, Sagesse +0,05.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Salve | 3 | 40 dégâts (saute sur 3 ennemis) |
| 55 | Flèches incendiaires | 4 | 55 dégâts à tous les ennemis + brûle (10 dégâts/tour; 2 tours) |
| 75 | Déluge | 4 | 90 dégâts en zone (4x4) + ralentit 1 pm (1 tour) |

| Rang | Effet |
|---|---|
| 1 · Éveil | +4 % dégâts physiques |
| 2 · Technique secrète | *Salve* : +25 % puissance, +1 portée |
| 3 · Discipline | +4 % dégâts |
| 4 · Technique ultime | *Flèches incendiaires* : +30 % puissance, +1 portée, -1 PA |
| 5 · Consécration | +8 % dégâts · *Déluge* : +35 % puissance, +1 portée |

### ☯ Maître-piégeur — voie Trappeur, style Pisteur

Le terrain est son arme : pièges et glyphes partout. Rendements : Sagesse +0,15, Défense +0,05.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Piège à mâchoires | 2 | Pose un piège : 60 dégâts + immobilise |
| 55 | Collet empoisonné | 2 | Pose un piège : 40 dégâts + poison (20 dégâts/tour; 3 tours) |
| 75 | Glyphe de capture | 3 | Trace un glyphe (3x3; 3 tours) : ennemis 45 dégâts + immobilisés |

| Rang | Effet |
|---|---|
| 1 · Éveil | +4 % dégâts |
| 2 · Technique secrète | *Piège à mâchoires* : +25 % puissance |
| 3 · Discipline | +10 % poisons |
| 4 · Technique ultime | *Collet empoisonné* : +30 % puissance |
| 5 · Consécration | +6 % dégâts · +1 PM · *Glyphe de capture* : +35 % puissance, +1 portée |

### ➶ Traqueur — voie Trappeur, style Tireur d'élite

Attire, affaiblit et cloue sa proie au sol. Rendements : Force +0,1, Sagesse +0,1.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Lasso renforcé | 2 | 50 dégâts + attire de 3 cases + ralentit 1 pm (1 tour) |
| 55 | Flèche de traque | 3 | 70 dégâts + -20% dégâts (2 tours) (critique si dos tourné) |
| 75 | Filet d'acier | 4 | 60 dégâts en zone (3x3) + immobilise (1 tour) |

| Rang | Effet |
|---|---|
| 1 · Éveil | +4 % dégâts physiques |
| 2 · Technique secrète | *Lasso renforcé* : +25 % puissance, +1 portée |
| 3 · Discipline | +4 % critique |
| 4 · Technique ultime | *Flèche de traque* : +30 % puissance, +1 portée, -1 PA |
| 5 · Consécration | +6 % dégâts · +4 % critique · *Filet d'acier* : +35 % puissance, +1 portée |

## Mage

### ✦ Archimage — voie Pyromancien, style Destructeur

La puissance brute des arcanes en zone. Rendements : Intelligence +0,15, Agilité +0,05.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Météore | 4 | 70 dégâts magiques en zone (3x3) + étourdit 1 tour (25%) |
| 55 | Nova arcanique | 3 | 80 dégâts magiques à tous les ennemis adjacents + repousse de 1 case |
| 75 | Apocalypse ardente | 4 | 120 dégâts magiques en zone (4x4) + brûle (15 dégâts/tour; 2 tours) |

| Rang | Effet |
|---|---|
| 1 · Éveil | +5 % dégâts magiques |
| 2 · Technique secrète | *Météore* : +25 % puissance, +1 portée |
| 3 · Discipline | +4 % critique |
| 4 · Technique ultime | *Nova arcanique* : +30 % puissance, -1 PA |
| 5 · Consécration | +8 % dégâts magiques · +4 % dégâts · *Apocalypse ardente* : +35 % puissance, +1 portée |

### ☄ Démoniste — voie Pyromancien, style Incendiaire

Malédictions et pactes : brûler l'ennemi à petit feu. Rendements : Intelligence +0,1, Sagesse +0,1.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Malédiction ardente | 3 | 50 dégâts magiques + brûle (15 dégâts/tour; 3 tours) + -1 PA (1 tour) |
| 55 | Pacte infernal | 2 | +40% dégâts et +1 PA (2 tours) |
| 75 | Siphon d'âme | 4 | 110 dégâts magiques (2 cibles) [Combo brûlure : bonus 40%] |

| Rang | Effet |
|---|---|
| 1 · Éveil | +4 % dégâts magiques |
| 2 · Technique secrète | *Malédiction ardente* : +25 % puissance, +1 portée |
| 3 · Discipline | 4 % vol de vie |
| 4 · Technique ultime | *Pacte infernal* : +30 % puissance |
| 5 · Consécration | +8 % dégâts · *Siphon d'âme* : +35 % puissance, +1 portée |

### ❄ Seigneur de l'hiver — voie Cryomancien, style Maître du givre

Le froid qui fige : immobiliser puis briser. Rendements : Sagesse +0,15, Intelligence +0,05.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Prison de glace | 3 | Immobilise l'ennemi (2 tours) + -20% dégâts (2 tours) |
| 55 | Blizzard | 4 | 60 dégâts magiques à tous les ennemis + ralentit 1 pm (2 tours) |
| 75 | Zéro absolu | 4 | 130 dégâts magiques + étourdit 1 tour (50%) [Combo ralentissement : bonus 40%] |

| Rang | Effet |
|---|---|
| 1 · Éveil | +5 % défense |
| 2 · Technique secrète | *Prison de glace* : +25 % puissance, +1 portée |
| 3 · Discipline | +6 % résistance magique |
| 4 · Technique ultime | *Blizzard* : +30 % puissance, +1 portée, -1 PA |
| 5 · Consécration | +6 % dégâts magiques · +6 % défense · *Zéro absolu* : +35 % puissance, +1 portée |

### ⧗ Chronomancien — voie Cryomancien, style Maître du givre

Maître du temps : donne des tours aux alliés, en vole aux ennemis. Rendements : Intelligence +0,1, Sagesse +0,1.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Accélération | 2 | +2 PM et +1 PA pour 2 tours (allié) |
| 55 | Distorsion | 3 | 60 dégâts magiques + -2 PA (1 tour) |
| 75 | Arrêt du temps | 3 | Immunité à tous les dégâts (1 tour; allié) |

| Rang | Effet |
|---|---|
| 1 · Éveil | +4 % dégâts magiques |
| 2 · Technique secrète | *Accélération* : +25 % puissance, +1 portée |
| 3 · Discipline | +5 % PV |
| 4 · Technique ultime | *Distorsion* : +30 % puissance, +1 portée, -1 PA |
| 5 · Consécration | +1 PA · +5 % résistance magique · *Arrêt du temps* : +35 % puissance, +1 portée |

## Druide

### ❤ Hiérophante — voie Aube, style Guérisseur

Le grand guérisseur : soigne tout le groupe à la fois. Rendements : Sagesse +0,15, Vitalité +0,05.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Floraison sacrée | 4 | Restaure 25% PV à tous les alliés |
| 55 | Rosée de l'aube | 3 | Soigne 25 PV/tour pendant 3 tours et +20% défense (3 tours; allié) |
| 75 | Renouveau | 4 | Restaure 120 PV + 30 dégâts aux ennemis adjacents |

| Rang | Effet |
|---|---|
| 1 · Éveil | +6 % soins |
| 2 · Technique secrète | *Floraison sacrée* : +25 % puissance |
| 3 · Discipline | +5 % résistance magique |
| 4 · Technique ultime | *Rosée de l'aube* : +30 % puissance, +1 portée, -1 PA |
| 5 · Consécration | +10 % soins · renaît avec 20 % PV · *Renouveau* : +35 % puissance, +1 portée |

### ✶ Oracle — voie Aube, style Inspirateur

Voit l'issue du combat : renforce l'équipe entière. Rendements : Sagesse +0,1, Intelligence +0,1.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Hymne de guerre | 3 | +20% dégâts et +1 PM pour l'équipe (2 tours) |
| 55 | Don de vitalité | 2 | +2 PA et +25% défense pour 2 tours (allié) |
| 75 | Prophétie | 4 | +1 PA et +25% résistance pour l'équipe (2 tours) |

| Rang | Effet |
|---|---|
| 1 · Éveil | +5 % soins |
| 2 · Technique secrète | *Hymne de guerre* : +25 % puissance |
| 3 · Discipline | +5 % défense |
| 4 · Technique ultime | *Don de vitalité* : +30 % puissance, +1 portée |
| 5 · Consécration | bénit l'équipe (+10 % défense) · +6 % soins · *Prophétie* : +35 % puissance |

### ⚡ Chaman — voie Courroux, style Colère de la nature

La tempête de la nature : foudre, épines et racines. Rendements : Intelligence +0,15, Force +0,05.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Tempête d'épines | 3 | 45 dégâts magiques en zone (3x3) + poison (15 dégâts/tour; 2 tours) |
| 55 | Foudre sauvage | 3 | 90 dégâts magiques (saute sur 2 ennemis) + ralentit 1 pm (1 tour) |
| 75 | Courroux de Gaïa | 4 | 130 dégâts magiques à tous les ennemis + immobilise (1 tour) |

| Rang | Effet |
|---|---|
| 1 · Éveil | +5 % dégâts magiques |
| 2 · Technique secrète | *Tempête d'épines* : +25 % puissance, +1 portée |
| 3 · Discipline | +10 % poisons |
| 4 · Technique ultime | *Foudre sauvage* : +30 % puissance, +1 portée, -1 PA |
| 5 · Consécration | +8 % dégâts magiques · *Courroux de Gaïa* : +35 % puissance, +1 portée |

### ☘ Métamorphe — voie Courroux, style Colère de la nature

Prend la forme de l'ours : encaisse et déchire au corps à corps. Rendements : Force +0,15, Vitalité +0,1.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Forme d'ours | 2 | +30% défense et +20% dégâts (3 tours) |
| 55 | Griffes sauvages | 3 | 85 dégâts + saignement (15 dégâts/tour; 2 tours) |
| 75 | Rugissement | 4 | 70 dégâts à tous les ennemis adjacents + étourdit 1 tour (30%) |

| Rang | Effet |
|---|---|
| 1 · Éveil | +5 % PV |
| 2 · Technique secrète | *Forme d'ours* : +25 % puissance |
| 3 · Discipline | +5 % défense · 3 % vol de vie |
| 4 · Technique ultime | *Griffes sauvages* : +30 % puissance, -1 PA |
| 5 · Consécration | +6 % dégâts · +6 % PV · *Rugissement* : +35 % puissance |

## Heal

### ❤ Grand prêtre — voie Sanctuaire, style Soigneur

Le soin à son sommet : personne ne tombe. Rendements : Sagesse +0,15, Intelligence +0,05.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Prière de guérison | 4 | Soigne 20 PV/tour pendant 3 tours à tous les alliés et +15% défense (3 tours) |
| 55 | Main de lumière | 3 | Restaure 40% PV + supprime les effets négatifs |
| 75 | Rayonnement | 4 | Restaure 90 PV à tous les alliés + 25 dégâts aux ennemis adjacents |

| Rang | Effet |
|---|---|
| 1 · Éveil | +6 % soins |
| 2 · Technique secrète | *Prière de guérison* : +25 % puissance |
| 3 · Discipline | +5 % PV |
| 4 · Technique ultime | *Main de lumière* : +30 % puissance, +1 portée, -1 PA |
| 5 · Consécration | +10 % soins · renaît avec 20 % PV · *Rayonnement* : +35 % puissance |

### ⛨ Bastion de lumière — voie Sanctuaire, style Gardien de lumière

Boucliers et immunités : l'équipe devient intouchable. Rendements : Sagesse +0,1, Vitalité +0,1.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Égide divine | 3 | +30% défense et immunité aux effets négatifs (2 tours; allié) |
| 55 | Dôme de lumière | 4 | +20% résistance et +10% esquive pour l'équipe (2 tours) |
| 75 | Sacrifice | 4 | Restaure 150 PV et immunité (1 tour; allié) |

| Rang | Effet |
|---|---|
| 1 · Éveil | +5 % défense |
| 2 · Technique secrète | *Égide divine* : +25 % puissance, +1 portée |
| 3 · Discipline | +6 % résistance magique |
| 4 · Technique ultime | *Dôme de lumière* : +30 % puissance, -1 PA |
| 5 · Consécration | +8 % défense · +6 % soins · *Sacrifice* : +35 % puissance, +1 portée |

### ✦ Exorciste — voie Inquisiteur, style Inquisiteur

La lumière qui brûle : purifie les groupes ennemis par le feu. Rendements : Intelligence +0,15, Sagesse +0,05.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Bûcher sacré | 4 | 60 dégâts magiques à tous les ennemis + brûle (12 dégâts/tour; 2 tours) |
| 55 | Sentence divine | 4 | 120 dégâts magiques (<30% pv) |
| 75 | Lumière aveuglante | 4 | 90 dégâts magiques en zone (3x3) + étourdit 1 tour (35%) |

| Rang | Effet |
|---|---|
| 1 · Éveil | +5 % dégâts magiques |
| 2 · Technique secrète | *Bûcher sacré* : +25 % puissance, +1 portée |
| 3 · Discipline | +4 % critique |
| 4 · Technique ultime | *Sentence divine* : +30 % puissance, +1 portée, -1 PA |
| 5 · Consécration | +8 % dégâts magiques · +4 % dégâts · *Lumière aveuglante* : +35 % puissance, +1 portée |

### ⚔ Croisé — voie Inquisiteur, style Inquisiteur

Combat au premier rang, protégé par sa foi. Rendements : Intelligence +0,1, Vitalité +0,1.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Marteau de foi | 3 | 75 dégâts magiques + -1 PA (1 tour) |
| 55 | Ferveur du croisé | 2 | +30% dégâts et +20% défense (2 tours) |
| 75 | Châtiment final | 4 | 150 dégâts magiques + tue si <20% PV |

| Rang | Effet |
|---|---|
| 1 · Éveil | +4 % défense · +3 % dégâts magiques |
| 2 · Technique secrète | *Marteau de foi* : +25 % puissance, +1 portée |
| 3 · Discipline | +5 % PV |
| 4 · Technique ultime | *Ferveur du croisé* : +30 % puissance |
| 5 · Consécration | +6 % dégâts · 4 % vol de vie · *Châtiment final* : +35 % puissance, +1 portée |

## Invocateur

### ♣ Maître des chimères — voie Meneur de meute, style Meneur de meute

Ses familiers deviennent des bêtes de guerre. Rendements : Intelligence +0,1, Vitalité +0,1.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Sauvagerie | 2 | L'invocation gagne +30% dégâts et +2 PM (2 tours) |
| 55 | Carapace | 2 | L'invocation gagne +40% défense et immunité aux effets négatifs (2 tours) |
| 75 | Assaut de la meute | 3 | L'invocation attaque (dégâts = 40 + niveau/2) + saignement (15 dégâts/tour; 2 tours) |

| Rang | Effet |
|---|---|
| 1 · Éveil | invocations +8 % |
| 2 · Technique secrète | *Sauvagerie* : +25 % puissance |
| 3 · Discipline | invocations +10 % |
| 4 · Technique ultime | *Carapace* : +30 % puissance |
| 5 · Consécration | invocations +15 % · +5 % PV · *Assaut de la meute* : +35 % puissance, +1 portée |

### ☠ Nécromancien — voie Meneur de meute, style Lien vital

Draine la vie des ennemis et la rend à l'équipe par ses familiers. Rendements : Intelligence +0,1, Sagesse +0,1.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Moisson d'âmes | 3 | L'invocation restaure 30 PV à tous les alliés et +1 PM (2 tours) |
| 55 | Peste noire | 3 | 65 dégâts magiques + poison (15 dégâts/tour; 3 tours) |
| 75 | Sceau de la mort | 4 | 100 dégâts magiques + -2 PA (1 tour) |

| Rang | Effet |
|---|---|
| 1 · Éveil | +6 % soins |
| 2 · Technique secrète | *Moisson d'âmes* : +25 % puissance |
| 3 · Discipline | 4 % vol de vie |
| 4 · Technique ultime | *Peste noire* : +30 % puissance, +1 portée, -1 PA |
| 5 · Consécration | invocations +10 % · +6 % soins · *Sceau de la mort* : +35 % puissance, +1 portée |

### ✦ Médium — voie Spirite, style Spirite

Canalise les esprits : sorts de zone et entraves. Rendements : Intelligence +0,15, Agilité +0,05.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Possession | 3 | 70 dégâts magiques + immobilise (1 tour) |
| 55 | Vague spectrale | 4 | 70 dégâts magiques en zone (3x3) + -20% dégâts (1 tour) |
| 75 | Tempête d'âmes | 4 | 100 dégâts magiques à tous les ennemis + étourdit 1 tour (25%) |

| Rang | Effet |
|---|---|
| 1 · Éveil | +5 % dégâts magiques |
| 2 · Technique secrète | *Possession* : +25 % puissance, +1 portée |
| 3 · Discipline | +4 % critique |
| 4 · Technique ultime | *Vague spectrale* : +30 % puissance, +1 portée, -1 PA |
| 5 · Consécration | +8 % dégâts magiques · *Tempête d'âmes* : +35 % puissance, +1 portée |

### ☾ Spectre — voie Spirite, style Spirite

À moitié dans l'au-delà : intouchable et glacial. Rendements : Intelligence +0,1, Agilité +0,1.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Pas spectral | 1 | Invisible et +30% esquive (2 tours) |
| 55 | Toucher glacé | 3 | 80 dégâts magiques (ignore 40% défense) + ralentit 1 pm (1 tour) |
| 75 | Forme spectrale | 3 | Immunité aux dégâts physiques et +1 PA (2 tours) |

| Rang | Effet |
|---|---|
| 1 · Éveil | +4 % dégâts magiques |
| 2 · Technique secrète | *Pas spectral* : +25 % puissance |
| 3 · Discipline | +5 % PV |
| 4 · Technique ultime | *Toucher glacé* : +30 % puissance, +1 portée, -1 PA |
| 5 · Consécration | +6 % dégâts · +1 PM · *Forme spectrale* : +35 % puissance |

## Sylvain

### ❤ Gardien ancestral — voie Gardien, style Gardien de la Sylve

La forêt protège les siens : soins et écorce pour tous. Rendements : Sagesse +0,15, Vitalité +0,05.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Bénédiction de la sève | 3 | Restaure 60 PV et +25% défense (2 tours; allié) |
| 55 | Racines protectrices | 3 | +30% résistance pour l'équipe (2 tours) |
| 75 | Cœur de chêne | 4 | Restaure 25% PV à tous les alliés + supprime les effets négatifs |

| Rang | Effet |
|---|---|
| 1 · Éveil | +6 % soins |
| 2 · Technique secrète | *Bénédiction de la sève* : +25 % puissance, +1 portée |
| 3 · Discipline | +5 % défense |
| 4 · Technique ultime | *Racines protectrices* : +30 % puissance, -1 PA |
| 5 · Consécration | +10 % soins · +5 % défense · *Cœur de chêne* : +35 % puissance |

### ♣ Esprit des bois — voie Gardien, style Esprit de la Sylve

Fait pousser la forêt sur le champ de bataille. Rendements : Sagesse +0,1, Intelligence +0,1.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Bosquet | 3 | Trace un glyphe (3x3; 3 tours) : alliés soigne 15 | ennemis immobilisés |
| 55 | Lianes étrangleuses | 3 | 60 dégâts magiques en zone (3x3) + immobilise (1 tour) |
| 75 | Colère des anciens | 2 | L'invocation gagne +40% dégâts et +30% défense (2 tours) |

| Rang | Effet |
|---|---|
| 1 · Éveil | invocations +8 % |
| 2 · Technique secrète | *Bosquet* : +25 % puissance, +1 portée |
| 3 · Discipline | +4 % dégâts magiques |
| 4 · Technique ultime | *Lianes étrangleuses* : +30 % puissance, +1 portée, -1 PA |
| 5 · Consécration | invocations +15 % · +4 % dégâts magiques · *Colère des anciens* : +35 % puissance |

### ✿ Rose noire — voie Ronces, style Ronces

Beauté vénéneuse : poisons et saignements à profusion. Rendements : Intelligence +0,15, Sagesse +0,05.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Épines vénéneuses | 4 | 40 dégâts magiques à tous les ennemis + poison (15 dégâts/tour; 3 tours) |
| 55 | Saignée florale | 3 | 70 dégâts magiques + saignement (20 dégâts/tour; 2 tours) |
| 75 | Jardin mortel | 4 | Trace un glyphe (3x3; 3 tours) : ennemis 40 dégâts + poison (20 dégâts/tour; 2 tours) |

| Rang | Effet |
|---|---|
| 1 · Éveil | +10 % poisons |
| 2 · Technique secrète | *Épines vénéneuses* : +25 % puissance, +1 portée |
| 3 · Discipline | +4 % dégâts magiques |
| 4 · Technique ultime | *Saignée florale* : +30 % puissance, +1 portée, -1 PA |
| 5 · Consécration | +15 % poisons · +5 % dégâts magiques · *Jardin mortel* : +35 % puissance, +1 portée |

### ⚘ Mycologue — voie Ronces, style Ronces

Spores et champignons : endort, empoisonne et piège. Rendements : Intelligence +0,1, Sagesse +0,1.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Spores soporifiques | 3 | 40 dégâts magiques en zone (3x3) + étourdit 1 tour (30%) |
| 55 | Champignon explosif | 2 | Pose un piège : 70 dégâts + poison (15 dégâts/tour; 2 tours) |
| 75 | Nuage pourrissant | 4 | 90 dégâts magiques en zone (3x3) + -20% dégâts (2 tours) |

| Rang | Effet |
|---|---|
| 1 · Éveil | +4 % dégâts magiques |
| 2 · Technique secrète | *Spores soporifiques* : +25 % puissance, +1 portée |
| 3 · Discipline | +10 % poisons |
| 4 · Technique ultime | *Champignon explosif* : +30 % puissance |
| 5 · Consécration | +6 % dégâts · +10 % poisons · *Nuage pourrissant* : +35 % puissance, +1 portée |

## Géomancien

### ⛨ Forgeron runique — voie Bâtisseur, style Bâtisseur

Grave des runes protectrices dans la pierre. Rendements : Défense +0,15, Vitalité +0,05.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Rune de pierre | 3 | Trace un glyphe (3x3; 3 tours) : alliés +25% défense et soigne 10 |
| 55 | Peau de diamant | 2 | Immunité aux dégâts physiques et +20% dégâts (1 tour) |
| 75 | Forteresse de pierre | 4 | +40% résistance pour l'équipe (2 tours) |

| Rang | Effet |
|---|---|
| 1 · Éveil | +5 % défense |
| 2 · Technique secrète | *Rune de pierre* : +25 % puissance, +1 portée |
| 3 · Discipline | invocations +10 % |
| 4 · Technique ultime | *Peau de diamant* : +30 % puissance |
| 5 · Consécration | +8 % défense · mécanismes +10 % dégâts · *Forteresse de pierre* : +35 % puissance |

### ◆ Gemmologue — voie Bâtisseur, style Geôlier

Le cristal emprisonne : cages, éclats et pétrification. Rendements : Intelligence +0,1, Défense +0,1.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Cage de cristal | 3 | Immobilise l'ennemi (2 tours) + -20% dégâts (1 tour) |
| 55 | Éclats de quartz | 3 | 55 dégâts magiques (saute sur 3 ennemis) + ralentit 1 pm (1 tour) |
| 75 | Pétrification | 4 | 90 dégâts magiques + étourdit 1 tour (60%) |

| Rang | Effet |
|---|---|
| 1 · Éveil | +4 % dégâts magiques |
| 2 · Technique secrète | *Cage de cristal* : +25 % puissance, +1 portée |
| 3 · Discipline | +5 % défense |
| 4 · Technique ultime | *Éclats de quartz* : +30 % puissance, +1 portée, -1 PA |
| 5 · Consécration | +6 % dégâts magiques · +4 % dégâts · *Pétrification* : +35 % puissance, +1 portée |

### ✸ Tellurgiste — voie Sismique, style Séisme

Réveille la terre : failles, magma et cataclysmes. Rendements : Intelligence +0,15, Sagesse +0,05.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Faille sismique | 3 | 60 dégâts magiques en zone (3x3) + repousse de 1 case |
| 55 | Magma | 4 | 80 dégâts magiques à tous les ennemis + brûle (12 dégâts/tour; 2 tours) |
| 75 | Cataclysme tellurique | 4 | 130 dégâts magiques en zone (4x4) + étourdit 1 tour (30%) |

| Rang | Effet |
|---|---|
| 1 · Éveil | +5 % dégâts magiques |
| 2 · Technique secrète | *Faille sismique* : +25 % puissance, +1 portée |
| 3 · Discipline | +4 % critique |
| 4 · Technique ultime | *Magma* : +30 % puissance, +1 portée, -1 PA |
| 5 · Consécration | +8 % dégâts magiques · +4 % dégâts · *Cataclysme tellurique* : +35 % puissance, +1 portée |

### ☼ Seigneur des dunes — voie Sismique, style Geôlier

Le sable avale tout : enlise, aveugle et engloutit. Rendements : Intelligence +0,1, Sagesse +0,1.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Sables mouvants | 3 | Trace un glyphe (3x3; 3 tours) : ennemis ralentis 2 pm + -20% dégâts |
| 55 | Tourbillon de sable | 4 | 50 dégâts magiques à tous les ennemis + -20% dégâts (1 tour) |
| 75 | Engloutissement | 4 | 120 dégâts magiques + attire de 2 cases + immobilise (1 tour) |

| Rang | Effet |
|---|---|
| 1 · Éveil | +4 % dégâts magiques |
| 2 · Technique secrète | *Sables mouvants* : +25 % puissance, +1 portée |
| 3 · Discipline | +5 % défense |
| 4 · Technique ultime | *Tourbillon de sable* : +30 % puissance, +1 portée, -1 PA |
| 5 · Consécration | +6 % dégâts · +1 PM · *Engloutissement* : +35 % puissance, +1 portée |

## Ingénieur

### ✸ Artilleur — voie Démolisseur, style Démolisseur

Obus et frappes lourdes sur les groupes. Rendements : Force +0,15, Sagesse +0,05.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Obus incendiaire | 4 | 70 dégâts en zone (3x3) + brûle (12 dégâts/tour; 2 tours) |
| 55 | Mine paralysante | 3 | Pose un piège (mine) : 90 dégâts + immobilise; explose en croix si on la déclenche |
| 75 | Frappe orbitale | 4 | 160 dégâts en zone (3x3) (ignore 30% défense) |

| Rang | Effet |
|---|---|
| 1 · Éveil | mécanismes +10 % dégâts |
| 2 · Technique secrète | *Obus incendiaire* : +25 % puissance, +1 portée |
| 3 · Discipline | +4 % dégâts physiques |
| 4 · Technique ultime | *Mine paralysante* : +30 % puissance, -1 PA |
| 5 · Consécration | mécanismes +15 % dégâts · +5 % dégâts · *Frappe orbitale* : +35 % puissance, +1 portée |

### ➶ Saboteur — voie Démolisseur, style Flingueur

Fumée, chevrotine et IEM : désorganise l'ennemi. Rendements : Force +0,1, Agilité +0,1.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Grenade fumigène | 3 | 40 dégâts en zone (3x3) + -20% dégâts (2 tours) |
| 55 | Chevrotine | 3 | 70 dégâts à tous les ennemis adjacents + repousse de 2 cases |
| 75 | Balle IEM | 4 | 100 dégâts + -2 PA (1 tour) |

| Rang | Effet |
|---|---|
| 1 · Éveil | +4 % dégâts physiques |
| 2 · Technique secrète | *Grenade fumigène* : +25 % puissance, +1 portée |
| 3 · Discipline | +4 % critique |
| 4 · Technique ultime | *Chevrotine* : +30 % puissance, -1 PA |
| 5 · Consécration | +6 % dégâts · +4 % critique · *Balle IEM* : +35 % puissance, +1 portée |

### ⚙ Ingénieur de siège — voie Mécanicien, style Mécanicien

Tourelles surpuissantes et blindage réactif. Rendements : Défense +0,1, Force +0,1.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Surchauffe | 2 | L'invocation gagne +40% dégâts et +20% défense (2 tours) |
| 55 | Blindage réactif | 2 | +35% défense et +20% résistance magie (2 tours) |
| 75 | Réparation d'urgence | 3 | Restaure 30% PV + supprime les effets négatifs |

| Rang | Effet |
|---|---|
| 1 · Éveil | invocations +8 % |
| 2 · Technique secrète | *Surchauffe* : +25 % puissance, +1 portée |
| 3 · Discipline | mécanismes +10 % dégâts |
| 4 · Technique ultime | *Blindage réactif* : +30 % puissance |
| 5 · Consécration | invocations +15 % · mécanismes +10 % dégâts · *Réparation d'urgence* : +35 % puissance, +1 portée |

### ✶ Tacticien — voie Mécanicien, style Mécanicien

Drones et matériel pour toute l'équipe. Rendements : Défense +0,1, Sagesse +0,1.

| Niv. | Sort exclusif | PA | Effet |
|---|---|---|---|
| 40 | Drone soigneur | 3 | Soigne 20 PV/tour pendant 3 tours à tous les alliés |
| 55 | Kit de survie | 2 | Restaure 70 PV et +20% défense (2 tours; allié) |
| 75 | Surcharge d'équipe | 4 | +1 PA et +20% dégâts pour l'équipe (1 tour) |

| Rang | Effet |
|---|---|
| 1 · Éveil | +6 % soins |
| 2 · Technique secrète | *Drone soigneur* : +25 % puissance |
| 3 · Discipline | +5 % défense |
| 4 · Technique ultime | *Kit de survie* : +30 % puissance, +1 portée |
| 5 · Consécration | +8 % soins · bénit l'équipe (+8 % défense) · *Surcharge d'équipe* : +35 % puissance |
