# Combats de donjon dans une salle intérieure (arène = décor)

Objectif : les quatre salles d'un donjon de Nation du mode Aventure ne se jouent plus « sur la carte, à
l'endroit de la rencontre » mais **dans la salle intérieure du château ou du donjon**. Comme partout en
Aventure, le décor *est* l'aire de combat ; une fois la salle nettoyée, un portail s'allume dans la porte du
fond et mène à la salle suivante.

> **Priorité courante — intensité et lisibilité.** Les sections V550–V556 décrivent l’existant à auditer, pas une validation visuelle ou Android. Pour les nouveaux travaux, appliquer [`docs/zimut2/phase3/RECETTE_DONJON.md`](zimut2/phase3/RECETTE_DONJON.md) et [`mistral/PHASE_03.md`](../mistral/PHASE_03.md) : héros et invocations visibles, informations tactiques lisibles, ancrage et proportions cohérents, FX expressifs sans masque, code `BoardColors` préservé et mesures sur appareil. La vidéo Dofus est une inspiration de principes uniquement ; aucune reproduction à l’identique ni copie d’asset. Ne pas recréer les personnages 3D.

## Ce qui tourne aujourd'hui

Tout le circuit est branché sur la vue Iso du mode Aventure (`AdventureIso` → `IsoCombat`), sans dépendre des
planches : la salle est construite avec les ouvrages de fortification déjà installés.

| Élément | Où |
|---|---|
| Salle courante d'un donjon (1..4), noms, paliers | `prototype/zimut/scripts/Dungeons.gd` |
| Construction de la salle (sol, murs, porte, portail éteint) | `prototype/zimut/scripts/adventure_iso/AdvIsoRoom.gd` |
| Combat en mode salle, portail, enchaînement | `prototype/zimut/scripts/adventure_iso/IsoCombat.gd` |
| Entrée du donjon sans écran d'équipe | `AdventureIso._enter_dungeon` |
| Test headless | `prototype/zimut/tests/test_dungeon_salles.gd` (inscrit par `tests/ci/test_dungeon_salles.ci`) |

## La salle (kit modulaire, déc. 2026)

`AdvIsoRoom.build(biome, type, salle)` renvoie `{root, layout, portal_node, door, background}`. La salle est
bâtie pièce par pièce selon une composition originale de Zimut — rien n'est généré par IA ni découpé :

- **plateau** de `N = 10` cases (`IsoGridView.STEP`), posé à l'origine, sans aucun obstacle : `layout` est
  exactement ce qu'`IsoCombat` attend d'une arène de carte (`origin`, `n`, `obs`, `free`) ;
- **sol** : une dalle de pierre par case de combat (la grille se lit dans la pierre), joints, biseaux, grain,
  marge d'une case autour du plateau, ombre de contact au pied des murs ;
- **murs** de pierre de taille sur les deux côtés que la caméra a dans le dos (−x, −z), 3,8 m, avec corniche ;
  **piliers** engagés toutes les 3 cases et pilier d'angle ; **murets** bas à l'avant (ils ferment la salle sans
  cacher les combattants) ;
- **porte** à double battant au milieu du mur du fond (nœud `door`), chambranle clair, embrasure sombre ;
- **torches** (flamme qui vacille, halo chaud sur le mur) et, dans les salles de château, **bannières** et un
  **tapis** d'apparat de la porte vers l'avant ;
- **accessoires** de la Nation (caisses, tonneaux, sacs, bancs, tables, statues, lanternes — pas de maisons
  ni d'étals) le long des murs, dans la marge : rien sur le plateau ;
- **couleurs** : `AdvIsoRoom.PALETTE` (pierre, dalles, apparat, bois, mousse) pour chacune des dix Nations ;
  les salles basses (`donjon`) sont plus sombres et plus ternes, avec mousse et fissures, sans tapis ;
- **textures dessinées par le code** (`_floor_tex`, `_stone_tex`, `_wood_tex`, `_cloth_tex`, `_flame_tex`),
  128 px, mises en cache : ≈ 15 ms par texture sur ordinateur ;
- matériaux sans éclairage, relief peint (face +z claire, face +x plus sombre, dessus éclairé) ;
- tout est **déterministe** (graine = biome + type + salle) : une salle a toujours le même décor.

### Le reste de la salle (V550)

Le plateau n'occupe qu'une partie de la pièce : 3 cases de salle derrière lui jusqu'aux murs, et le sol de la
salle file jusqu'au bas de l'écran. Le plateau se distingue par ses dalles plus claires et un liseré doré.
Autour (tout dessiné par le code) :

- **estrade** au milieu du mur du fond, trois marches : **trône** doré à coussins (salles de château) ou
  **autel** à chandelles (salles basses), **tapisserie** aux grandes armoiries derrière, deux **braseros**,
  deux **étendards**, deux **statues sur socle** (statues des planches de la Nation, sinon silhouette de pierre) ;
- **écus aux armoiries** de la Nation (champ couleur d'apparat, chevron et besants d'or) entre les torches et
  les bannières des murs ; **colonnes** rondes entre les murs et le plateau ;
- **avant de la salle** (rien de haut, pour ne jamais couvrir une case) : colonnes vues en coupe, rosace de
  pierre au sol, tables de banquet basses de part et d'autre du tapis (salles de château) ;
- la **porte** est dans le mur du fond, au-delà du coin du plateau ; le portail s'y allume à la victoire.

Planche facultative pour Mistral : `prompts_sprites/mistral/salles_et_abords.md` — accessoires de salle (`sal_*`),
découpés par `tools/decor_wk.py` et rangés le long des murs dès qu'ils existent.

Le type de salle suit le palier : salles hautes du château pour le donjon final (celui du Gardien et de la
Pierre), salles basses (crypte, oubliettes, réserve, antre) pour les paliers intermédiaires.

## Le portail de fin de salle

1. La porte est fermée (deux battants de bois) pendant le combat.
2. À la victoire, `GameManager.game_ended(true)` déclenche `IsoCombat._on_game_ended` : après
   `PORTAL_DELAY` (1,1 s, le temps que la fenêtre de résultat s'ouvre), `show_portal()` efface les battants, affiche le portail de
   la Nation avec un halo de la couleur du biome et une animation d'allumage (0,6 s), et propose un bouton
   « SALLE 2/4 — Galerie » (ou « SORTIR DU DONJON » après la 4e).
3. `through_portal()` : `Dungeons.begin()` prépare la salle suivante (`current_room` a déjà été avancé par
   `Dungeons.win_room` pendant la victoire) puis la scène de combat est rechargée — on enchaîne sans repasser
   par la carte, avec les ennemis, le niveau et l'effet de salle (`ROOM_POWER`) de la nouvelle salle.
4. Après la 4e salle, le portail ramène à la carte (`GameSettings.adventure_scene()`), l'expédition est
   terminée.
5. La fenêtre de résultat garde son bouton « RETOUR À L'AVENTURE » : quitter le donjon reste possible à tout
   moment, la progression est conservée salle par salle.

## Ce qui reste

- **Planches peintes** (`prompts_sprites/interieurs/`, `tools/planches_salles.py`) : abandonnées au profit du
  kit modulaire — une image par salle respecte mal la grille et ne peut pas passer devant les combattants.
  Les fiches restent utiles pour des accessoires d'intérieur dessinés (trônes, autels, râteliers…) à ranger
  le long des murs.
- **Vue Monde ouvert 3D** (`Adventure3D`, `AdventureOpen3D`) : l'entrée de donjon y passe encore par
  l'écran d'équipe puis le combat Tactique. Router cette vue vers la salle suppose d'appliquer le même décor
  au plateau Tactique (`GridManager`) ; c'est une étape séparée.

## Vérifications

```bash
cd prototype/zimut
godot --headless --path . -s tests/test_dungeon_salles.gd    # salle, portail, enchaînement
godot --headless --path . -s tests/test_iso_combat.gd        # combat sur la carte : non régressé
```

Le test de salle contrôle : le type de salle par palier, le plateau 10 × 10 sans obstacle, le sol, les murs,
la porte, le portail éteint avant la victoire, puis en jeu (scène `IsoCombat` chargée depuis `AdventureIso`)
le plateau de la salle, l'allumage du portail et le passage à la salle 2.

## L'étage en coupe (V551)

Autour de la grande salle, on voit le reste de l'étage « en coupe », comme sur un plan de donjon
(`AdvIsoRoom._neighbours`) :

- **Derrière les murs du fond** : des pièces voisines, avec leurs sols un ton plus sombres, leurs cloisons pleine
  hauteur, leurs portes (embrasure sombre et linteau), leurs torches et leurs meubles contre la cloison du fond.
- **Devant le plateau** : la grande salle se ferme par des murets coupés bas, à 6,5 m du plateau. Ils ont des
  passages, dont celui du tapis. Au-delà s'ouvrent d'autres pièces, en dalles ou en parquet.
- **Thèmes des pièces**, tirés au sort par salle : bibliothèque (rayonnages de livres dessinés), dortoir (lits),
  réserve, armurerie (râteliers), cuisine (foyer allumé) et chapelle. Les meubles en planches Mistral
  (`acc_*`, `sal_*`) sont utilisés quand ils existent pour la Nation.

## Une pièce entière, cadrée (V552)

La salle de donjon est composée comme une seule pièce originale de Zimut qui remplit l'écran tout en préservant
la lecture du combat (`AdvIsoPiece`, appelé par `AdvIsoRoom.build`). L'étage en coupe de V551 n'est plus utilisé.

- **Cadrage** : les murs du fond montent jusqu'en haut de l'écran et se perdent dans l'ombre. Le sol s'arrête à
  4 m du plateau. Les deux murs de devant sont vus de dos, en silhouette sombre : bas et ébréchés devant le
  plateau, ils remontent jusqu'en haut aux deux bords de l'écran. Au-delà, c'est le noir.
- **Thèmes** : le donjon final a une salle du trône (hautes fenêtres et rais de lumière, lustres, estrade et
  trône, tapis, statues, braseros). Les paliers alternent entre :
  - le cachot : étais de bois, cellule à barreaux, chaînes, toiles d'araignée, échelle, chandelles, trappe à pointes ;
  - la bibliothèque : rayonnages sur deux étages avec galerie, échelles, vitrail, pupitres, livres épars.
- **Géométries de combat** : des meubles sont posés SUR le plateau, avec le type d'obstacle `decor`. Ils sont
  infranchissables et coupent la ligne de vue. La salle les dessine, donc IsoGridView ne pose pas de dalle.
  - Il y a 6 gabarits (quatre coins, pièce maîtresse au centre, moulinet, croix, rangées décalées, semis),
    retournés et pivotés au hasard, avec une graine fixe par salle.
  - Les cases libres restent toujours d'un seul tenant.
- **Meubles par thème** :
  - cachot : chevalet, piloris, vierge de fer, cage, billot, brasero à fers, étai, fosse à pointes ;
  - trône : statues, colonnes brisées, armures, braseros, table de banquet, muret, bassin ;
  - bibliothèque : rayonnages bas, tables de lecture, globes, piles de livres, pupitres, colonnes.

## Les salles de chaque Nation (V553)

Chaque Nation a ses quatre salles : Vestibule, Galerie, Sanctuaire intérieur et Salle du Gardien
(`AdvIsoDecor.NATION_ROOMS`). La salle du Gardien a toujours le décor emblématique de la Nation.

| Nation | Vestibule | Galerie | Sanctuaire | Gardien |
|---|---|---|---|---|
| Forêt | serre | bibliothèque | trône | arbre ancien |
| Brasier | forge | cachot | trône | volcan |
| Brumes | apothicaire | crypte | bibliothèque | marais |
| Montagne | mine | forge | trône | glacier |
| Vents | volière | observatoire | bibliothèque | sommet (ciel ouvert) |
| Ombres | cachot | crypte | rituel | sanctuaire des ombres |
| Désert | salle au trésor | bibliothèque | tombeau | temple solaire |
| Marées | aquarium | entrepôt | cachot | fonds marins |
| Cristaux | laboratoire | mine de cristaux | bibliothèque | géode |
| Rouages | atelier | entrepôt | salle des machines | cœur mécanique |

Le trône, le cachot et la bibliothèque restent dessinés à la main (`AdvIsoPiece`). Les autres salles sont
décrites par une fiche (`AdvIsoDecor.SPECS`) :

- **Matières** : matière des murs (pierre, roche, bois, métal, glace, grès, corail, cristal) et du sol.
- **Murs** : éléments verticaux, bandeau haut (verrières, vitraux, coulées de lave, hiéroglyphes, engrenages,
  stalactites…) et objets accrochés aux murs.
- **Pièce** : accessoires des marges, suspensions et effets (lave, braises, brume, bulles, poissons, rayons,
  lucioles, vapeur…).
- **Plateau** : meubles posés sur le plateau, avec une liste pour 1 case, 2 cases et 2 × 2.
- **Ambiance** : fond, voile d'ombre et teinte (bleu sous l'eau, rouge au volcan).

Toutes les textures sont procédurales, aux couleurs de la Nation. Les accessoires des planches de la Nation sont
utilisés quand ils existent. Construire une salle prend 0,35 s au plus sur PC, textures comprises.

## Plateaux de forme libre (V554)

Le plateau de salle n'est plus un carré de 10 × 10. Une forme jouable est découpée dans un cadre de 12 × 12
(`AdvIsoPiece._layout_cells`) :

- **Formes** : rond, île, losange, croix, deux zones reliées par un couloir, anneau autour d'un vide central, L,
  carré grignoté. Chaque forme est orientée au hasard, avec une graine fixe par salle. Chaque thème a ses formes
  préférées : île ou anneau au volcan, deux zones au marais et au cachot, anneau au rituel et à la géode…
- **Garde-fous** :
  - de 66 à 94 cases jouables, pour que les combats durent comme avant ;
  - une seule région, sans aucun passage d'une seule case de large ;
  - les meubles (2 à 4 petits, parfois un long ou un 2 × 2) sont toujours entourés de cases jouables.
- **Cases hors plateau** : de type `void`, comme sur la carte. On ne peut pas y marcher (sauf en volant) et elles
  ne coupent pas la vue. Leur aspect dépend du thème :
  - lave (volcan) ;
  - eau (marais, glacier, aquarium) ;
  - nuages sous le vide (sommet) ;
  - gouffre avec ses parois (cachot, crypte, rituel, mines, géode, salles des machines…) ;
  - ailleurs, le sol de la pièce garni de quelques accessoires.
- **Rendu** : le sol clair du plateau et le liseré doré suivent le contour case par case, en un seul maillage.

## Monstres procéduraux des Nations (V556)

`Bestiaire.gd` (données, statistiques, sorts) et `AdvIsoProcActor.gd` (modèles dessinés par le code) ajoutent
six familles de monstres, chacune déclinée aux couleurs et à l'élément de chaque Nation (30 monstres).

| Famille | Rôle | Sorts |
|---|---|---|
| Golem | colosse lent et robuste | poing (effet de l'élément), écrasement qui repousse, séisme annoncé en croix, carapace |
| Élémentaire | lanceur volant | trait à distance, explosion annoncée, contact, sort propre à l'élément (bourrasque, étreinte d'ombre, vague, glyphe de flammes, prison de givre…) |
| Automate | machine de guerre | salve en ligne, coup de piston qui repousse, jet en cône annoncé, surchauffe |
| Limon | gluant qui se régénère | engloutir (immobilise), crachat acide, flaque gluante (glyphe qui ralentit), résorption |
| Spectre | vole à travers tout | toucher spectral, cri qui étourdit, lien qui attire |
| Sentinelle | immobile, protège ses alliés | rayon à longue portée, onde qui repousse, aura protectrice |

Chaque Nation a trois de ces monstres (`Bestiaire.NATION_MOBS`) : les deux premiers sur la carte, les trois en
donjon.

- **Combats de la vue Iso** : une partie des ennemis est remplacée par ces monstres (`Bestiaire.mix`).
  - Sur la carte, un ou deux selon la taille du groupe.
  - En salle de donjon, la moitié des sbires, un de plus dans les dernières salles.
  - Le Gardien n'est jamais remplacé.
- **Statistiques** : elles viennent du type de base de `ennemis.txt`, avec les multiplicateurs de la famille.
- **Animation** : respiration, flottement, pièces qui tournent, frappe, coup reçu et chute.
- **Portraits** : la timeline affiche une image du modèle, rendue une fois au début du combat puis gardée.
