# Sorts : contraintes de placement

Depuis la V473, un sort peut imposer **où** et **à quelle distance** il se lance, et sa zone
d'effet peut prendre plusieurs formes. Tout se déclare dans la colonne `Effet` de
`prototype/zimut/data/sorts.txt`, entre crochets, à la fin du texte : c'est `Combat.parse`
(`scripts/Combat.gd`, `_apply_placement_tags`) qui les lit.

Aucun guillemet et **aucune virgule** dans un texte d'effet : `DataLoader.gd` lit le CSV avec un
simple `split(",")`.

## Étiquettes

| Étiquette | Effet |
|---|---|
| `[min 2]` | Portée minimale : impossible de viser plus près que 2 cases (zone morte). Bornée à `portée - 1`. |
| `[ligne]` | Le sort ne part que sur la même ligne ou la même colonne que le lanceur. |
| `[croix]` | Même ligne, même colonne ou même diagonale. |
| `[diagonale]` | Uniquement sur une diagonale. |
| `[zone ligne 4]` | Zone de 4 cases, projetée depuis la case visée à l'opposé du lanceur. |
| `[zone croix 2]` | Croix de 2 cases de bras, soit 9 cases (équivalent plein d'un 3x3). |
| `[zone anneau 2]` | Couronne à 2 cases du centre, soit 8 cases (n'inclut pas le centre). |
| `[zone losange 2]` | Losange (« rond » du plateau), soit 13 cases. |
| `[zone carre 4]` | Carré de 4 × 4, soit 16 cases. |
| `[zone cone 4]` | Cône de 4 cases de portée, ouvert depuis le lanceur, soit 12 cases. |
| `[tir ami]` | La zone touche aussi les alliés (et les invocations alliées), jamais le lanceur. |
| `[guet]` | Le lanceur se met en garde : le premier adversaire qui **termine un déplacement** à son contact encaisse une riposte (60 % de son meilleur sort d'attaque). `[guet 2]` garde deux tours. |

Les formes historiques restent valables : `en zone (3x3)` = carré de 9 cases.

## Nombre de cases

| Forme | Cases |
|---|---|
| `ligne r` | `r` |
| `anneau r` | `4r` |
| `croix r` | `1 + 4r` |
| `losange r` | `1 + 2r(r+1)` |
| `carre r` | `r²` |
| `cone r` | éventail plein : 4 cases à r = 2, 7 à r = 3, 12 à r = 4, 17 à r = 5 |

Repères utiles pour rester équilibré : une croix 2 = 9 cases (même surface qu'un 3x3, sans les
angles), un losange 2 = 13 cases (≈ +45 % de surface, à compenser par −10 à −15 % de dégâts), une
ligne 4 = 4 cases (bien plus étroit : garder les dégâts par cible, éventuellement +5 à +10 %).

## Croissance avec le niveau du sort

`Combat.level_perks` donne `+1` case de zone aux **niveaux 4 et 8** (comme la portée des sorts
utilitaires), plafonnée par `Combat.ZONE_CAP` et réservée aux **sorts d'attaque** (les glyphes et
les zones de soin gardent leur taille). La fiche et l'infobulle l'annoncent
(« zone +1 au niv. 4 »), et `CharacterSheetUI` affiche la portée sous la forme `2-8`.

## Riposte (guet) et encerclement

Deux règles de positionnement s'ajoutent aux étiquettes :

- **Guet / riposte** — `[guet]` pose le statut « En garde » sur le lanceur. Dans
  `GameManager.try_move`, après le déplacement, `_guet_reactions` fait riposter toute unité en
  garde dont un adversaire vient d'occuper une case adjacente (`_resolve_guet`), puis consomme le
  statut. Le riposte n'est ni un sort ni une action : il ne coûte ni PA ni PM, ne déclenche pas
  d'enchaînement, et se contente de 60 % du meilleur sort d'attaque du gardien. L'IA évite de
  venir se coller à une unité en garde (`TurnManager._cell_score`).
- **Encerclement** — `GameManager._refresh_board_markers` compte, pour chaque unité, le nombre de côtés
  (4 directions) occupés par un adversaire vivant (`flanked`). `Combat.calc_damage` applique
  `StatEffects.FLANK_MULT` (×1,12) dès que la cible est prise sur **deux** côtés ou plus — jamais
  cumulé avec le bonus de dos (×1,25), qui reste le meilleur coup. L'état est rafraîchi après
  chaque action (`_after_action`) et après chaque téléportation, donc les aperçus de dégâts et
  l'IA lisent la même valeur que la résolution.

## Où ces règles s'appliquent

- `GameManager.spell_range_cells` : portée, portée minimale, ligne de vue, alignement (joueur + IA).
- `GameManager.get_aoe_cells` / `_attack_targets` : forme de zone, orientation, tirs amis.
- `TurnManager._candidate_cells` / `_plan_move` (`_fit_range`) : l'IA ne se place plus hors de la
  bande `[min, portée]` de ses sorts et évite de bombarder ses alliés.
- `GridManager` et `adventure_iso/IsoGridView` : cases grisées, aperçu de zone, texte « ALLIÉ ».

## Vérifications

```bash
cd prototype/zimut
godot --headless --path . -s tests/test_combat.gd            # formes, étiquettes, croissance
godot --headless --path . -s tests/test_sorts_placement.gd   # contrôle des données réelles
godot --headless --path . -s tests/test_encerclement_guet.gd  # riposte de guet et bonus d'encerclement
godot --headless --path . -s tests/test_terrain.gd            # terrain, zone de contrôle, cônes
```

`test_sorts_placement.gd` échoue si une étiquette est mal orthographiée, ignorée, si une portée
minimale dépasse la portée, ou si une famille de contrainte disparaît des données.

## Équilibrage des styles (V499)

La diagonale et la croix d'alignement existaient dans le moteur depuis la V473 sans qu'aucun sort ne
les utilise. Chaque classe a maintenant **un sort `[croix]`** (ligne, colonne ou diagonale) et **un
sort `[diagonale]`** (diagonale stricte), choisis pour leur thème : rayons, traits, javelots, tirs
percés. La ligne reste représentée (14 sorts), et le reste du catalogue demeure **libre** : la
majorité des attaques ne dépend que de la portée maximale.

| Classe | `[ligne]` | `[croix]` | `[diagonale]` | `[min]` | Formes de zone | Attaques libres |
|---|---|---|---|---|---|---|
| Tank | Ancrage, Charge du titan | Lancer de bouclier | Javelot lourd (min 2) | 3 | croix, **losange**, carré | 19 / 25 |
| Assassin | Shuriken | Fente | Ombre mortelle | 3 | croix, **ligne**, carré | 19 / 25 |
| Chasseur | Volée de flèches, Flèche empoisonnée, Balle perforante | Tir en rafale | Tir perçant ultime | 4 | croix, carré, losange, anneau, cône, ligne | 22 / 31 |
| Mage | Brise-esprit | Foudre | Rayon ardent | 2 | croix, carré, losange, ligne | 22 / 27 |
| Druide | Foudre sauvage | Éclat d'aurore | Frappe de l'aube | 2 | croix, anneau, **cône** | 11 / 16 |
| Heal | Trait de lumière, Colère céleste | Éclair sacré | Rayon purificateur (min 2) | 3 | croix, losange, **carré** | 5 / 11 |
| Invocateur | Chaîne d'âmes | Rayon spectral | Trait spectral | 2 | croix, losange, cône | 13 / 18 |
| Sylvain | Saignée florale | Ronce | Racines étrangleuses (min 2) | 3 | croix, losange, **cône** | 11 / 16 |
| Géomancien | Colonne d'ambre | Lance de cristal | Fracture | 2 | croix, carré, losange, ligne | 19 / 24 |
| Artificier | Balle IEM | Grappin mécanique | Tir de précision | 3 | croix, carré, losange, anneau | 10 / 16 |

Total : 14 `[ligne]`, 10 `[croix]`, 10 `[diagonale]`, 27 `[min]` — et **151 attaques sur 209 (72 %)**
sans autre contrainte que la portée maximale.

Les portées minimales nouvelles visent les classes qui n'en avaient qu'une (Tank, Assassin, Heal,
Sylvain) : `Charge`, `Ruée dévastatrice`, `Acide corrosif`, `Châtiment final`, plus `Fouet épineux`,
`Rayon purificateur`, `Racines étrangleuses` et `Voile mortel`.

Cinq sorts de zone changent de forme pour sortir du tout-croix, avec les dégâts ajustés à la surface
(voir « Nombre de cases ») :

- `Écrasement tellurique` (Tank) : croix 2 → **losange 2** (9 → 13 cases), 106 → 90 dégâts.
- `Voile mortel` (Assassin) : mono-cible → **ligne 3** + `[min 2]`, 62 → 54 dégâts.
- `Fureur de la nature` (Druide) : mono-cible → **cône 3** (7 cases), 50 → 40 dégâts.
- `Bûcher sacré` (Heal) : « tous les ennemis » → **carré 3** ciblé, 60 → 55 dégâts.
- `Pluie de graines` (Sylvain) : « tous les ennemis » → **cône 4** (12 cases), dégâts inchangés.

`test_sorts_placement` verrouille désormais cet équilibre : au moins 10 sorts par alignement, au moins
deux formes de zone par classe, au moins une attaque à portée minimale par classe, et **au moins 60 %
des attaques sans contrainte autre que la portée maximale** — pour que la dimension « diagonale » ne
puisse pas retomber en sommeil.

## Garde et tir ami (V500)

Deux règles transverses manquaient encore à l'appel dans certaines classes :

- **`[guet]`** (riposte sur le premier adversaire qui vient au contact) n'existait que chez Tank et
  Sylvain. La posture de garde rejoint `Pas de l'ombre` (Assassin), `Roulade` (Chasseur) et
  `Armure de pierre` (Géomancien) : 6 sorts, 5 classes.
- **`[tir ami]`** ne touchait que 6 classes sur 10. Elle s'ajoute à quatre grosses zones —
  `Écrasement tellurique` (Tank), `Fiole toxique` (Assassin), `Fureur de la nature` (Druide) et
  `Bûcher sacré` (Heal) — soit 15 sorts, et **les dix classes** ont désormais un sort qui éclabousse
  les alliés : la zone n'est jamais gratuite.

Deux formes de zone de plus ferment l'écart de variété : `Tremblement de terre` (Tank) devient un
**carré 3** ciblé (58 → 46 dégâts) et `Acide corrosif` (Assassin) une **flaque carrée 3** qui conserve
sa portée minimale (60 → 50). Toutes les classes ont maintenant **au moins trois formes de zone**.

## Taux d'attaques libres ramené à deux tiers (V501)

Treize attaques de plus portent une contrainte, en priorité dans les classes les plus permissives
(Mage et Géomancien en tête). Le reste du catalogue garde la liberté de viser.

| Classe | Attaques | Libres V500 | Libres V501 |
|---|---|---|---|
| Tank | 25 | 19 | 17 |
| Assassin | 25 | 19 | 17 |
| Chasseur | 31 | 22 | 21 |
| Mage | 27 | 22 | 19 |
| Druide | 16 | 11 | 10 |
| Heal | 11 | 5 | 5 |
| Invocateur | 18 | 13 | 12 |
| Sylvain | 16 | 11 | 11 |
| Géomancien | 24 | 19 | 16 |
| Artificier | 16 | 10 | 10 |

**138 attaques libres sur 209, soit 66 % (deux sur trois)** ; `test_sorts_placement` verrouille ce taux.

- Portées minimales : `Colère des éléments` (3), `Distorsion`, `Éboulement`, `Pétrification`,
  `Jugement du paladin`, `Écrasement tellurique`, `Peste noire`, `Sceau de lumière` (2),
  `Tir du chasseur` (3) — 36 sorts à zone morte.
- Alignements : `Lance de glace` (ligne), `Lame de grès` et `Danse des lames` (croix),
  `Lame de l'ombre` (diagonale) — 15 lignes, 12 croix, 11 diagonales.

## Mécaniques transverses des sorts (V501)

| Mécanique | Où c'est réglé | Règle actuelle | Évolue au niveau ? |
|---|---|---|---|
| Lancers par tour | `Combat.max_casts`, appliqué par `GameManager` (`e["casts"]`) | 3 lancers à 1-2 PA, 2 à 3 PA, 1 à 4 PA ; une invocation de créature par tour ; l'étiquette `[N/tour]` fixe la limite dans les données et **prime** sur la règle des PA | oui depuis V502 (+1 lancer au niveau de sort 8) |
| Portée (PO) | `GameManager` (`po_bonus`), `Combat.range_bonus`, `Voies.apply_spell_mods` | +PO des caractéristiques et des objets sur tout sort non personnel ; +1 aux niveaux de sort 4 et 8 pour les sorts **utilitaires ciblés**, et pour tout sort portant `[po evolutive]` ; une variante de voie peut la modifier | oui (utilitaires et `[po evolutive]`) |
| Cible requise | `Combat.parse` (`target`) | `enemy`, `ally`, `self` (aucune cible), `cell`, `free_cell`, `any_entity` ; l'étiquette `[soi]` force le lanceur comme cible, sans ligne de vue ni portée minimale | non |
| Critique | `StatEffects.crit_chance` | 5 % + Agilité / 400 + objets + talents, plafonné à 60 % ; `mark` = critique garanti ; « critique si dos tourné » = bonus de dos | oui (agilité, objets, talents) |

`tests/test_sorts_mecaniques_v501.gd` contrôle ces quatre mécaniques : barème des lancers par tour et
volumétrie des sorts concernés, paliers de portée et `range_scales`, vocabulaire des cibles et présence
des différentes familles, formule et plafond du critique.

## Mécaniques réglables dans les données (V502)

Trois étiquettes de la colonne « Effet » rendent paramétrables les mécaniques ci-dessus, sans toucher au
code d'une classe ni à une table annexe. Elles s'écrivent à la fin de l'effet, comme les contraintes de
placement, et `Combat.parse` les lit en même temps.

| Étiquette | Effet | Évolution au niveau de sort |
|---|---|---|
| `[1/tour]`, `[2/tour]`, `[3/tour]` | nombre de lancers autorisés par tour (`Combat.max_casts`), plafonné à 3 ; prime sur la règle dérivée du coût en PA, dans les deux sens (desserre un sort de 3 PA, resserre un sort de 1 PA) | +1 lancer au niveau 8 |
| `[po evolutive]` | la portée du sort suit les paliers de `Combat.range_scales` : +1 au niveau de sort 4, +2 au niveau 8 — y compris sur une attaque ou un soin, qui d'ordinaire montent en puissance | oui, par construction |
| `[soi]` | sort lancé sur soi-même : aucune cible à désigner (`target = self`), `needs_los = false`, portée minimale annulée. Appliqué après `[zone …]`, il transforme un sort de zone centré sur le lanceur en sort sans cible | non |

Usages actuels : `[1/tour]` sur `Ombre`, `Téléportation`, `Roulade`, `Pas de l'ombre` et `Garde haute`
(évasion, garde) — un seul usage par tour ; `[2/tour]` sur `Étincelle` et `Lasso renforcé` ;
`[3/tour]` sur `Éclair` (3 PA, desserré de 2 à 3 lancers) ; `[po evolutive]` sur `Tir précis`,
`Tir du chasseur`, `Flèche de traque`, `Lance de glace`, `Rayon ardent` et `Colère des éléments` ;
`[soi]` sur `Nova arcanique`, `Nova de givre` et `Rugissement`.

Le critique de sort (`[crit +8%]`) est décrit plus bas, section « Critique propre au sort ».

`tests/test_sorts_mecaniques_v502.gd` contrôle les trois étiquettes (lecture, priorité sur la règle des PA,
paliers de niveau, annulation de la portée minimale) et l'équilibre des deux classes allongées.

## Chasseur et Mage : de l'allonge contre des contraintes (V502)

Les deux classes de tir direct gagnent de la portée sur **tous** leurs sorts à distance : **+2 PO jusqu'à
4 PO, +1 PO au-delà, plafond 10**. En contrepartie, leurs attaques les plus longues reçoivent une portée
minimale ou un alignement : ils tirent loin, mais plus au contact.

| Classe | Attaques | Libres V500 | Libres V501 | Libres V502 | Libres V503 |
|---|---|---|---|---|---|
| Tank | 25 | 19 | 17 | 17 | **15** |
| Assassin | 25 | 19 | 17 | 17 | **16** |
| Chasseur | 31 | 22 | 21 | 9 | 9 |
| Mage | 27 | 22 | 19 | 11 | 11 |
| Druide | 16 | 11 | 10 | 10 | 10 |
| Heal | 12 | 6 | 6 | 6 | 6 |
| Invocateur | 18 | 13 | 12 | 12 | 12 |
| Sylvain | 16 | 11 | 11 | 11 | 11 |
| Géomancien | 24 | 19 | 16 | 16 | **10** |
| Artificier | 16 | 10 | 10 | 10 | 10 |
| **Total** | **210** | **152 (72 %)** | **139 (66 %)** | **119 (57 %)** | **110 (52 %)** |

Comptage sur les lignes de `data/sorts.txt` (attaques au sens de `Combat.parse`) ; `test_sorts_placement`
compte, lui, tout ce que les classes embarquent (sorts de voie et debuffs qui frappent) et verrouille un
taux ≥ 50 %. Le Tank, l'Assassin et le Géomancien reçoivent le même traitement en V503 (voir plus bas).

- Portées minimales ajoutées : `Tir explosif`, `Nuée empoisonnée`, `Flèche de feu`, `Flèche-grappin`,
  `Lasso renforcé` (2 PO) ; `Pluie de flèches`, `Tir ciblé`, `Gerbe de glace`, `Averse ardente`,
  `Déluge de plomb`, `Flèche de traque` (3 PO) ; `Trait de glace`, `Explosion`, `Tempête de feu`,
  `Désintégration` (2 PO) ; `Éclair en chaîne`, `Chaîne de foudre`, `Sphère d'annihilation`, `Météore` (3 PO).
- `Flèche enflammée` passe en `[croix]`.
- Restent libres (portée maximale pour seule contrainte) : `Tir précis`, `Tir de dispersion`, `Tir d'estoc`,
  `Flèche de glace`, `Tir de recul`, `Salve`, `Flèches incendiaires`, `Déluge`, `Filet d'acier` côté
  Chasseur ; `Boule de feu`, `Éclair`, `Étincelle`, `Mur de flammes`, `Nova de givre`, `Nova arcanique`,
  `Apocalypse`, `Apocalypse ardente`, `Malédiction ardente`, `Siphon d'âme`, `Blizzard` côté Mage. Chaque
  classe garde donc une attaque longue libre et une attaque de contact, pour ne pas laisser de zone morte.

`test_sorts_placement` verrouille le nouveau taux (≥ 56 %) ; `tests/test_attire_poussee.gd` suit la
nouvelle portée (`Tir précis` 7 PO, `Flèche du destin` 10 PO, plafond atteint).

## Critique propre au sort (V503)

Le coup critique n'était réglé que par les caractéristiques, les objets et les talents. Il devient aussi un
paramètre de sort, comme les lancers et la portée :

| Étiquette | Effet | Évolution au niveau de sort |
|---|---|---|
| `[crit +8%]` | `Combat.calc_damage` ajoute ce bonus à la chance de critique du lanceur, plafonnée à `StatEffects.CRIT_MAX` (60 %) | +2 points au niveau 8 |

Usages : `Tir ciblé` (+10), `Flèche de traque` et `Frappe sournoise` (+8), `Lance de glace`, `Rayon ardent`
(+8), `Tir précis` et `Pointe de roc` (+6), `Éclair` (+5). La description du sort annonce « Chance de
critique : +N % », et l'aperçu de dégâts en tient compte.

## Les autres avancées de la V503

- **Cache de `Combat.parse` indexé** : la clé retient le niveau de sort, le multiplicateur, le coût, la portée
  et l'effet. Un sort analysé avant que son niveau ne soit posé est réanalysé ensuite, au lieu de figer un
  profil faux — le piège qui avait obligé `max_casts` à lire sa limite sans passer par `parse`.
- **Matrice de styles par classe** : `test_sorts_placement` construit pour chaque classe la couverture des
  six axes d'attaque (libre, portée minimale, ligne, croix, diagonale, zone) et exige au moins cinq axes,
  dont l'attaque libre. Les dix classes en couvrent six.
- **IA qui garde ses distances** : `TurnManager._fit_range` ramène la distance de tir préférée dans la bande
  `[portée mini, portée max]` d'un sort offensif. Un tireur dont le sort a une zone morte recule d'abord,
  puis tire : `test_ia_tactique` le vérifie sur un sort d'essai `[min 3]`.
- **Équilibrage** : Tank (−2), Assassin (−1) et Géomancien (−6) reçoivent le traitement de la V502 —
  `[croix]` sur `Tremblement de terre`, `Onde de fracas` et `Lame fatale`, `[min 2]`/`[min 3]` et
  `[diagonale]` sur l'artillerie du Géomancien — sans perdre leur attaque libre. Les contraintes posées sur
  des sorts centrés sur le lanceur ont été écartées : elles ne mordaient pas.

## Téléportations et déplacements (V501)

Deux sorts se téléportent : `Ombre` (Assassin, 1 PA — derrière l'ennemi) et `Téléportation` (Mage,
2 PA — près d'une case alliée ou ennemie). L'Artificier échange sa place avec un mécanisme
(`Transposition`, balise). Tant que la téléportation n'était pas comptée comme un déplacement, un héros
pouvait se repositionner trois fois dans le même tour : `_validate_swap` s'applique maintenant à
`kind == "teleport"` (un seul déplacement par tour, refusé si l'unité est immobilisée), comme pour
l'inversion de l'Artificier.

V503 : `Téléportation de groupe` (Mage, 4 PA + 1 PM, 4 PO, niveau 40) utilise enfin `tele = "group"` — le
lanceur se pose sur la case visée, puis chaque allié vivant se place au plus près (les constructions et les
balises restent en place). Comme les autres téléportations, elle compte pour le déplacement du tour.

Pistes pour étendre la mobilité (non implémentées, à valider) : `Feuille au vent` (Sylvain),
`Roulade` (Chasseur) et `Pas de l'ombre` (Assassin) sont des esquives — elles pourraient devenir des
déplacements courts qui conservent leur bonus.

## Évolution de sorts (idée haut niveau, à cadrer)

Les briques existent déjà : `[combo …]` et `[enchaînement après …]` modifient les dégâts selon l'état de
la cible ou le sort précédent, `Voies.apply_spell_mods` applique des variantes (puissance, portée, PA) et
`spell_levels` fait monter les sorts. Une évolution de sort pourrait donc être un **choix du joueur**
(2 ou 3 variantes exclusives) débloqué par une **condition d'usage** (lancer le sort N fois, achever une
cible avec lui) plutôt que par le seul niveau : la variante écrirait dans le même point d'entrée que les
voies, ce qui évite d'ajouter un système parallèle.
