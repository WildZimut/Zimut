# Effets de combat — planches d'assets (1024 × 1024)

27 images carrées pour les visuels de combat. Chaque image contient **un seul élément centré
avec de la marge**, aucun texte, aucun décor, aucune ombre portée au sol, **aucun trait de
mouvement ni onomatopée** (les effets de mouvement sont ajoutés par le jeu).

## Consignes communes (style)

Illustration cartoon de jeu vidéo tactique, style Wakfu/Dofus : contours nets, couleurs vives
et saturées, ombrage cel-shading simple, rendu propre et lisible en petit. Vue de face légèrement
en plongée (3/4), sauf indication contraire. Image carrée **1024 × 1024**.

## Règle des fonds

| Fond | Règle | Retrait |
|---|---|---|
| Noir pur `#000000` | **uniquement** les éléments qui émettent de la lumière (affichage en lumière additive : tout ce qui est sombre y disparaît) | clé sur noir / additif |
| Magenta uni `#FF00FF` (exact, normalisé après génération) | tout élément opaque, sombre ou à contours foncés | clé sur `#FF00FF` |

## Planches

### Vague 1

| Fichier | Élément | Sorts concernés | Fond |
|---|---|---|---|
| `rocher.png` | gros rocher massif, arêtes taillées, gris-brun, veines ambrées lumineuses, mousses | Avalanche, Éboulement, Fracas des montagnes | magenta |
| `eclats_roche.png` | six fragments de roche gris-brun, formes différentes, bien espacés | Avalanche, Éboulement, Fracas des montagnes (impact) | magenta |
| `plante_carnivore_bouton.png` | plante carnivore en bouton fermé, tige verte épaisse (image A) | Étreinte végétale, Ronces mortelles | magenta |
| `plante_carnivore_ouverte.png` | même plante, gueule grande ouverte, dents blanches, intérieur rose-rouge, feuilles à épines (image B) | Étreinte végétale, Ronces mortelles | magenta |
| `plante_carnivore_fermee.png` | même plante, gueule refermée en train de croquer (image C), sans trait de mouvement | Étreinte végétale, Ronces mortelles | magenta |
| `ronces_racines.png` | enchevêtrement de racines et ronces épineuses jaillissant vers le haut, brun / vert foncé, épines claires | Racine, Racines étrangleuses | magenta |
| `bouclier_lance.png` | bouclier rond de guerrier vu de face, métal bleu acier, bordure dorée, emblème de montagne | Lancer de bouclier | magenta |
| `vague_eau.png` | vague déferlante vue de côté, crête d'écume blanche enroulée, eau turquoise translucide | sorts d'eau / Marées | **magenta** (corrigé, contours foncés) |
| `eclairs.png` | trois éclairs verticaux distincts, bleu-blanc électrique, ramifications fines, halo bleu | Éclair, Éclair en chaîne, Foudre, Foudre céleste | noir |
| `explosion_flash.png` | flash d'explosion blanc-jaune en étoile (image A) | Explosion, Tir explosif, bombes de l'Artificier | noir |
| `explosion_feu.png` | boule de feu orange/jaune, flammes tourbillonnantes (image B) | idem | noir |
| `explosion_fumee.png` | nuage de fumée cartoon gris foncé avec braises orange (image C) | idem | **magenta** (corrigé : invisible en additif sur noir) |
| `meteore.png` | boule de roche en fusion, traînée de feu orange vers le haut à droite | Météore, Boule de feu | noir |
| `pique_cristal.png` | cristaux pointus d'ambre lumineux jaillissant du sol, lueur dorée interne | Pointe de roc, Lance de cristal, Colonne d'ambre | magenta |
| `glyphe_magique.png` | cercle magique runique vu exactement de dessus, lignes blanches lumineuses, symétrique | glyphes du Géomancien, du Chasseur, de l'Assassin | noir |

### Vague 2 (nouveaux)

| Fichier | Élément | Sorts concernés | Fond |
|---|---|---|---|
| `rayon_sacre.png` | rayon de lumière divine vertical tombant du ciel, doré et blanc, petites étincelles | Rayon sacré et sorts sacrés lumineux | noir |
| `arc_tranchant.png` | arc de coup de lame en croissant, blanc bleuté lumineux, épais au centre, effilé aux extrémités | coups d'épée / tranchants | noir |
| `impact_coup.png` | étoile d'impact cartoon de BD, jaune et blanc, branches irrégulières | impacts de coups | noir |
| `bulle_protection.png` | dôme protecteur translucide en bulle, doré, motifs hexagonaux légers, reflet brillant | bulles / protections | noir |
| `eclat_soin.png` | petite croix verte lumineuse, feuilles vertes et étincelles vert clair | soins | noir |
| `lame_ombre.png` | volute d'énergie d'ombre violette lumineuse en crâne fantomatique stylisé | sorts d'ombre | noir |
| `fleche.png` | flèche de chasseur parfaitement de profil, horizontale, pointe vers la droite, empennage rouge | tirs de flèche du Chasseur | magenta |
| `bombe.png` | bombe ronde cartoon noire avec reflet, mèche allumée et petite flamme | bombes de l'Artificier | magenta |
| `pique_glace.png` | pics de glace bleu clair translucides jaillissant du sol, facettes nettes | sorts de glace | magenta |
| `nuage_poison.png` | nuage toxique vert acide avec bulles et spores | poisons | magenta |
| `feuilles.png` | six feuilles vertes et deux pétales roses, formes variées, bien séparés | sorts végétaux à dégâts de zone | magenta |
| `fissure_sol.png` | crevasse vue exactement de dessus, bords de terre brune, lueur orange au fond | failles / trappes de feu | magenta |

## Alignement des 3 images de la plante carnivore

Même plante, même tige, même cadrage : le pied de la tige est au même endroit sur les trois
images (base centrée horizontalement à x = 512, base posée à y = 922, soit ~90 % de la hauteur),
la plante est entière dans chaque image (tige jamais coupée par le bord). Alignement vérifié et
corrigé au pixel près après génération.

**`plante_carnivore_planche.png`** (3072 × 1024, fond magenta) : les trois états en une seule
planche, 3 cases de 1024 × 1024 côte à côte (1 = bouton fermé, 2 = gueule ouverte, 3 = gueule
refermée qui croque), assemblées à partir des trois images alignées — pied strictement identique
dans chaque case.

## Prompts utilisés (bloc commun)

> Cartoon tactical video game illustration in the style of Wakfu/Dofus: clean bold outlines,
> vibrant saturated colors, simple cel-shading, crisp and readable at small size. Slight top-down
> 3/4 front view. A single element centered with wide margins all around. No text, no labels,
> no scenery, no ground shadow, no motion lines, no onomatopoeia. Square image 1024x1024.
> Background: solid flat magenta #FF00FF (ou pure black #000000), no gradient, no texture.

La consigne propre à chaque élément (sujet) est décrite dans les tableaux ci-dessus ; elle est
ajoutée au bloc commun pour régénérer une planche à l'identique.
