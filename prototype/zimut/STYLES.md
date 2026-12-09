# Styles de jeu (déc. 2026)

Chaque classe se joue d'au moins **3 façons**. Un style n'est pas une voie : il se joue avec l'une ou l'autre voie (« voies conseillées ») et c'est le choix des **10 sorts actifs du build** qui le définit. Chaque héros a 3 builds ; chaque build garde sa voie, ses rangs, son capital et son style.

- Fiche Personnages → SORTS : un bouton par style remplit le build avec 10 sorts adaptés (modifiable ensuite). Chaque sort affiche ses étiquettes (Frappe, Zone, Contrôle, Altérations, Soins, Renforts, Protection, Puissance, Invocations, Mobilité), calculées par le parseur de combat.
- Données : `data/styles.txt` (styles et poids des étiquettes), `data/sorts_styles.txt` (corrections d'étiquettes). Code : `scripts/Styles.gd`. Test : `tests/test_styles.gd` (≥ 6 sorts par style, ≥ 3 avant le niveau 20, builds proposés différents, chaque voie conseillée pour ≥ 2 styles).
- Ce fichier est généré par `tools/gen_styles_md.gd`.

## Tank

| Style | Voies conseillées | Sorts du style (niveau) |
|---|---|---|
| **⛨ Protecteur** — Encaisser, soigner et protéger l'équipe. | Rempart | Protection (1), Soin de combat (1), Garde haute (3), Cri de guerre (12), Rempart (18), Reprendre son souffle (24), Mur de pierre (35), Égide (55), Volonté de fer (62), Bastion vivant (85), Fureur du titan (95), Bouclier légendaire (100) |
| **⚔ Colosse** — Gros coups au corps à corps et frappes de zone. | Briseur ou Rempart | Coup de bouclier (1), Lancer de bouclier (2), Charge (5), Javelot lourd (7), Revers de bouclier (8), Frappe puissante (10), Entaille lourde (15), Balayage (28), Coup de tête (32), Brise-garde (44), Mêlée furieuse (48), Tremblement de terre (50), Marteau du colosse (58), Colère (65), Sentence (70), Ruée dévastatrice (75), Coup écrasant (80), Écrasement tellurique (90), Fureur du titan (95) |
| **✋ Provocateur** — Tenir les ennemis : repousser, ralentir, provoquer, affaiblir. | Rempart ou Briseur | Coup de bouclier (1), Lancer de bouclier (2), Charge (5), Provocation (20), Coup de tête (32), Intimidation (36), Mêlée furieuse (48), Tremblement de terre (50), Marteau du colosse (58), Ruée dévastatrice (75), Coup écrasant (80), Écrasement tellurique (90) |

## Assassin

| Style | Voies conseillées | Sorts du style (niveau) |
|---|---|---|
| **⚔ Exécuteur** — Coups critiques et achèvements sur une cible. | Lame | Lame fatale (1), Estoc rapide (3), Lame empoisonnée (8), Coup bas (10), Point faible (12), Fente (15), Croche-pied (18), Hémorragie (32), Frappe sournoise (44), Éviscération (50), Exécution (55), Voile mortel (62), Lame de l'ombre (80), Ombre mortelle (90), Coup final (100) |
| **☠ Empoisonneur** — Poisons et saignements qui usent l'ennemi. | Venin ou Lame | Poison (1), Lame empoisonnée (8), Fente (15), Hémorragie (32), Glyphe de venin (35), Frappe sournoise (44), Éviscération (50), Rafale de lames (70), Venin foudroyant (75), Danse macabre (95) |
| **☾ Ombre** — Harceler : se déplacer, désorienter, frapper puis disparaître. | Lame ou Venin | Coup bas (10), Croche-pied (18), Ombre (20), Menace sournoise (22), Disparition (24), Fil d'acier (28), Éviscération (50), Voile mortel (62), Venin foudroyant (75) |

## Chasseur

| Style | Voies conseillées | Sorts du style (niveau) |
|---|---|---|
| **➶ Tireur d'élite** — Tirs puissants de très loin sur une cible. | Œil de faucon | Tir précis (1), Flèche empoisonnée (12), Marque du prédateur (18), Piège à loup (25), Flèche de feu (30), Flèche-grappin (32), Tir du chasseur (38), Tir ciblé (45), Tir d'estoc (55), Œil de faucon (58), Flèche de glace (62), Tir de recul (65), Tir mortel (70), Tir légendaire (80), Tir de grâce (85), Flèche du destin (90) |
| **✸ Mitrailleur** — Volées et tirs de zone sur les groupes. | Œil de faucon ou Trappeur | Volée de flèches (3), Flèche empoisonnée (12), Tir explosif (20), Tir en rafale (22), Nuée empoisonnée (26), Flèche de feu (30), Tir du chasseur (38), Pluie de flèches (42), Tir ciblé (45), Gerbe de glace (48), Glyphe de flammes (50), Tir de dispersion (52), Averse ardente (68), Salve (75), Déluge de plomb (95), Tir perçant ultime (100) |
| **☯ Pisteur** — Pièges, balises et entraves : le terrain travaille pour lui. | Trappeur | Glyphe d'entrave (1), Balise de chasse (10), Filet (15), Piège à loup (25), Flèche-grappin (32), Rappel de balise (35), Gerbe de glace (48), Glyphe de flammes (50), Tir de dispersion (52), Tir d'estoc (55), Flèche de glace (62), Tir de recul (65) |

## Mage

| Style | Voies conseillées | Sorts du style (niveau) |
|---|---|---|
| **✦ Destructeur** — Sorts de zone dévastateurs. | Pyromancien | Éclair (1), Explosion (10), Mur de flammes (18), Nova de givre (28), Météore (35), Tempête de feu (55), Éclair en chaîne (58), Chaîne de foudre (65), Blizzard (70), Sphère d'annihilation (90), Apocalypse (100) |
| **☄ Incendiaire** — Brûlures et sorts ciblés qui enchaînent les combos. | Pyromancien ou Cryomancien | Boule de feu (1), Étincelle (3), Trait de glace (8), Brûlure (12), Foudre (15), Mur de flammes (18), Rayon ardent (38), Lance de glace (42), Gel (50), Tempête de feu (55), Brise-esprit (62), Colère des éléments (75), Désintégration (80), Foudroiement (85) |
| **❄ Maître du givre** — Ralentir, immobiliser, affaiblir et tenir. | Cryomancien | Bouclier magique (1), Armure de givre (5), Trait de glace (8), Nova de givre (28), Maléfice (45), Gel (50), Éclair en chaîne (58), Blizzard (70), Sphère d'annihilation (90) |

## Druide

| Style | Voies conseillées | Sorts du style (niveau) |
|---|---|---|
| **❤ Guérisseur** — Soins directs, soins sur la durée et purification. | Aube | Soin (1), Lueur apaisante (3), Régénération (8), Souffle de la forêt (12), Rosée purifiante (18), Chant de vie (30), Soin de groupe (35), Renaissance (50), Étreinte de vie (58), Éveil de la forêt (75), Résurrection (80), Grâce suprême (90) |
| **✶ Inspirateur** — Renforcer les alliés : PA, dégâts, défense. | Aube ou Courroux | Bénédiction (1), Régénération (8), Barrière (10), Souffle de la forêt (12), Écorce protectrice (15), Soin de groupe (35), Harmonie (42), Étreinte de vie (58), Bénédiction des anciens (62), Éveil de la forêt (75), Grâce suprême (90), Bénédiction ultime (95) |
| **⚔ Colère de la nature** — Frapper, ralentir et empoisonner avec la nature. | Courroux | Attaque sacrée (1), Éclat d'aurore (5), Tourbillon de feuilles (20), Fureur de la nature (22), Épines (25), Sceau de lumière (38), Frappe de l'aube (45), Rayon solaire (55), Attaque divine (65), Colère divine (70), Foudre céleste (85), Jugement (100) |

## Heal

| Style | Voies conseillées | Sorts du style (niveau) |
|---|---|---|
| **❤ Soigneur** — Garder tout le monde debout : soins, purifications, résurrection. | Sanctuaire | Bénédiction de vie (1), Toucher guérisseur (1), Gouttes de rosée (5), Prière (8), Onde apaisante (12), Lumière bénie (18), Mot de restauration (20), Prière rapide (28), Éclat de lumière (35), Sceau d'espoir (38), Soin supérieur (50), Pluie de lumière (58), Renaissance sacrée (62), Soin de groupe supérieur (65), Étreinte éternelle (85), Nova sacrée (90), Miracle (95), Soin ultime (100) |
| **⛨ Gardien de lumière** — Boucliers, résistances et immunités pour l'équipe. | Sanctuaire ou Inquisiteur | Bénédiction de vie (1), Bouclier de lumière (10), Lumière bénie (18), Aura de courage (22), Prière rapide (28), Voile de lumière (32), Sanctuaire (45), Soin supérieur (50), Intervention divine (55), Pluie de lumière (58), Soin de groupe supérieur (65), Protection vitale (80), Étreinte éternelle (85), Soin ultime (100) |
| **✦ Inquisiteur** — Lumière offensive : brûler, affaiblir, étourdir. | Inquisiteur | Éclair sacré (1), Trait de lumière (3), Purification (15), Châtiment sacré (25), Éclat de lumière (35), Rayon purificateur (42), Colère céleste (70), Nova sacrée (90) |

## Invocateur

| Style | Voies conseillées | Sorts du style (niveau) |
|---|---|---|
| **❤ Meneur de meute** — Invoquer et renforcer ses familiers. | Meneur de meute | Invoquer Golem de Pierre (1), Lien d'âme (3), Invoquer Archer Sylvestre (5), Rappel d'invocation (6), Invoquer Loup Spectral (10), Frénésie du familier (18), Attaque de l'invocation (20), Invoquer Requin des Marées (35), Coup de l'invocation (38), Pacte de sang (42), Buff de l'invocation (50), Invoquer Ent de Combat (62), Invoquer Élémentaire de Cristal (65), Invoquer Ombre (80), Légion des ombres (95), Invoquer Esprit de la Forêt (100) |
| **✦ Spirite** — Magie spectrale directe. | Spirite | Frappe spectrale (1), Trait spectral (8), Rayon spectral (12), Attaque de l'invocation (20), Éclat d'âme (22), Tempête spectrale (32), Coup de l'invocation (38), Chaîne d'âmes (45), Appel du néant (55), Explosion d'âme (58), Déferlement spectral (75), Fusion d'âmes (90) |
| **☯ Lien vital** — Soigner l'équipe à travers ses familiers. | Meneur de meute ou Spirite | Invoquer Golem de Pierre (1), Symbiose (1), Lien d'âme (3), Invoquer Archer Sylvestre (5), Rappel d'invocation (6), Invoquer Loup Spectral (10), Exorcisme (15), Frénésie du familier (18), Attaque de l'invocation (20), Offrande (25), Drain d'âme (28), Invoquer Requin des Marées (35), Coup de l'invocation (38), Pacte de sang (42), Buff de l'invocation (50), Invoquer Ent de Combat (62), Invoquer Élémentaire de Cristal (65), Bénédiction du lien (70), Invoquer Ombre (80), Légion des ombres (95), Invoquer Esprit de la Forêt (100) |

## Sylvain

| Style | Voies conseillées | Sorts du style (niveau) |
|---|---|---|
| **❤ Gardien de la Sylve** — Soins, écorce et protection de la forêt. | Gardien | Sève vitale (1), Sève régénératrice (12), Bourgeon guérisseur (18), Sève bienfaitrice (36), Sève purifiante (40), Soin de sève (50), Floraison (55), Souffle de vie (95) |
| **✦ Ronces** — Épines, poisons et zones. | Ronces | Épine (3), Poison de ronce (10), Fouet épineux (15), Nuée de spores (26), Racines étrangleuses (45), Soin de sève (50), Tempête de feuilles (75), Pluie de graines (80), Tempête de pétales (100) |
| **♣ Esprit de la Sylve** — Arbres et invocations qui tiennent le terrain. | Gardien ou Ronces | Invoquer Archer Sylvestre (1), Lierre (8), Invoquer Arbre (20), Étreinte végétale (30), Invoquer Loup Spectral (32), Racine (35), Invoquer Sarriette (48), Invoquer Ent de Combat (65), Invoquer Tronc (88), Tempête de pétales (100) |

## Géomancien

| Style | Voies conseillées | Sorts du style (niveau) |
|---|---|---|
| **⛨ Bâtisseur** — Piliers, murailles et glyphes protecteurs. | Bâtisseur | Glyphe de grès (1), Invoquer Pilier (1), Rappel de pierre (3), Armure de pierre (12), Glyphe de roche (20), Invoquer Muraille (22), Glyphe sismique (50), Glyphe de fer (58), Pierre vivante (88) |
| **✸ Séisme** — Zones qui frappent et bousculent. | Sismique ou Bâtisseur | Caillou (3), Lance de cristal (10), Pointe de roc (15), Avalanche (30), Glyphe sismique (50), Éruption (62), Tempête de sable (65), Grondement (70), Fracas des montagnes (95), Cataclysme minéral (100) |
| **⛓ Geôlier** — Immobiliser, repousser et enfermer l'ennemi. | Sismique ou Bâtisseur | Gangue de pierre (8), Poussière aveuglante (18), Glyphe de roche (20), Éboulement (35), Regard de pierre (36), Entrave sismique (42), Glyphe sismique (50), Grondement (70), Séisme ambré (80), Fracas des montagnes (95) |

## Ingénieur

| Style | Voies conseillées | Sorts du style (niveau) |
|---|---|---|
| **✸ Démolisseur** — Bombes, mines et explosions. | Démolisseur ou Mécanicien | Poser Bombe (1), Poser Bombe incendiaire (8), Poser Mine (10), Poser Bombe assourdissante (30), Mine à fragmentation (44), Glyphe de surcharge (50), Onde de choc (58), Roquette (60), Poser Charge à fragmentation (65), Rafale de mitraillette (70), Bombe à fragmentation (88) |
| **⚙ Mécanicien** — Tourelles et mécanismes solides. | Mécanicien | Déclencheur (1), Rappel (3), Couplage (6), Propulseur (12), Piège à ressort (15), Poser Tourelle (20), Renforcement (26), Transposition (30), Poser Balise de transposition (35), Glyphe de surcharge (50), Poser Tourelle lourde (55), Arsenal total (100) |
| **➶ Flingueur** — Armes à feu : tirs directs, recul et contrôle. | Démolisseur ou Mécanicien | Pistolet à ressort (1), Piège à ressort (15), Bolas mécanique (18), Pistolet à silex (20), Poser Bombe assourdissante (30), Grappin mécanique (36), Tir de précision (40), Onde de choc (58), Roquette (60), Canon à main (75), Fusil à pompe (80), Tir d'artillerie (95) |

