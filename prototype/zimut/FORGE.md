# Forge — système de rangs, fusion et amélioration (implémenté)

## Principe
- Les ressources (Fer, Bois, Cuir, Magie, Venin) existent en **rangs 1 à 10** (clé de sauvegarde : `Fer` = R1, `Fer@2` = R2, …).
- Les équipements ont un **rang 1 à 10** : chaque rang ajoute **+12 %** aux stats de base (affiché « Nom R3 »).

## Onglets de la Forge (V559 — nouvelle forge)
Quatre onglets, toujours dans cet ordre : **Forger · Améliorer · Fortifier · Broyer**.

1. **Forger** : on part du **héros**. Sa silhouette montre ses 10 emplacements (▲ = un objet meilleur est forgeable).
   Un emplacement touché affiche au plus **3 propositions** (`ForgeAdvisor.gd`) :
   - *Prêt à forger* : le meilleur objet forgeable tout de suite (au plus haut rang possible), s'il bat l'objet porté ;
   - *Prochain palier* : mieux encore, mais il manque des ressources (avec où les trouver, ou une fusion en un bouton) ;
   - *Autre voie* (ou *Option polyvalente* sans voie) : le meilleur choix pour l'autre voie du héros.
   Les objets sont notés selon les **priorités** du héros (1 à 3 caractéristiques, ×3) : par défaut celles de la recette
   de sa voie principale, sinon de sa classe ; modifiables (« Modifier »), sauvegardées dans `forge_prio`.
   **Tout le catalogue** garde la liste complète, les filtres, le tri et le choix du rang de fabrication (1–10) :
   rang 1 = coût normal ; rang N>1 = ressources de rang N (quantité /5, min. 1) et or × rang.
2. **Améliorer** : tout équipement (porté ou dans le sac) passe du rang N au rang N+1 pour 1 ressource de rang N+1 de
   son type principal + de l'or (piste de rang 1 → 10). S'il manque cette ressource, la **fusion** est proposée sur place
   (« Fondre puis améliorer »). La vue **Fusion de ressources** (2 ressources de rang N + or → 1 de rang N+1) reste
   dans cet onglet ; toucher une ressource du bandeau l'ouvre aussi.
3. **Fortifier** : lignes d'éclats de caractéristique (une par caractéristique, verrou, retrait), grille des éclats
   possédés (caractéristique × rang 1–5), éclats de Pierre, Atelier d'éclats (fabriquer, fusionner 3 → 1, briser 1 → 2),
   Pierres Élémentaires, plafonds du héros porteur.
4. **Broyer** (ex-Briseur) : sélection multiple dans le sac, raccourcis (tout le Commun, tout le Rare, moins bons que
   l'équipé). Les objets fortifiés ne sont jamais pris par les raccourcis. Rend des ressources (+ 1 ressource de rang
   inférieur si rang ≥ 2). Confirmation avant destruction.

## Catalogue (V561)
`tools/gen_catalog.py` étoffe `data/stuff.txt` et `data/craft.txt` (421 objets, une recette chacun) :
- **Casque, Armure, Gants, Bottes** : à chaque tranche (1, 12, 23 … 100), une pièce en **Fer** (défense, vitalité,
  force, un peu d'intelligence : Tank, Artificier, Champion, Magnétiseur), deux en **Cuir** — cuir de chasse (agilité, force :
  Assassin, Chasseur) et cuir sylvestre (agilité, intelligence : Sylvain, Invocateur) — et une en **Tissu**
  (intelligence, sagesse : Mage, Heal, Druide, Géomancien). Colonne « Matière » dans `stuff.txt`.
  Les classes suivent : Sylvain et Invocateur ont l'Agilité en A (répartition Intelligence/Agilité),
  le Géomancien revient au Tissu (V561 : Intelligence/Sagesse en priorité de forge), et deux héros
  en Fer le rejoignent, débloqués au niveau 25 du joueur : le **Champion** (Force/Défense) et le
  **Magnétiseur** (Intelligence/Défense). Répartition : 4 héros par matière.
  Une pièce s'améliore avec la ressource de sa matière (Fer, Cuir, Bois pour le Tissu).
- **Bagues, colliers/amulettes, boucles, capes, boucliers** : 2 à 4 objets par tranche (guerrier, rôdeur, arcane).
- **Familles d'armes** (épées, haches, arcs, bâtons) prolongées jusqu'au niveau 100.
- Statistiques de base = budget du niveau × poids du type, réparti selon la matière / l'orientation.

## Rareté à la forge (V561)
Chaque recette a une rareté **naturelle** (selon son niveau : Commun < 34, Rare < 67, Épique < 90, Légendaire).
Le catalogue de la Forge permet d'en choisir une autre : coût ×1 / ×1,5 / ×2,2 / ×3,2 (relatif à la naturelle),
or ×1 / ×2 / ×4 / ×8, + Magie au-delà en Épique, + Magie et Venin en Légendaire. Au butin, la rareté reste tirée au sort.

## Vignettes
`tools/forge_icons.py` dessine (cairo) un visuel par objet du catalogue (`assets/ui/forge/items/`), les cadres de rareté,
les éclats de caractéristique, les éclats de Pierre, les Pierres Élémentaires et les ressources. `ForgeIcons.gd` les
assemble (cadre + dessin + badge de rang + marque de fortification). Nouvel objet dans `stuff.txt` / `craft.txt` :
relancer `python3 tools/forge_icons.py` (sinon une forme générique selon le type est utilisée).

## Coûts de fusion
| Rang visé | ≈ ressources R1 | Or |
|---|---|---|
| R2 | 2 | 10 |
| R3 | 4 | 20 |
| R4 | 8 | 40 |
| R5 | 16 | 80 |
| R6 | 32 | 160 |
| R7 | 64 | 320 |
| R8 | 128 | 640 |
| R9 | 256 | 1280 |
| R10 | 512 | 2560 |

Constantes ajustables dans `ProgressionManager.gd` (MAX_RANK, RANK_BONUS, FUSE_RATIO, UPGRADE_QTY). Tests : `tests/test_forge.gd`, `tests/test_forge_v5.gd`.
