# Effets de combat — planches d'assets (1024 × 1024)

15 images carrées générées pour les visuels de combat (dégâts, zones, projectiles).
Chaque image contient **un seul élément centré avec de la marge**, aucun texte, aucun décor,
aucune ombre portée au sol.

## Consignes communes (style)

Illustration cartoon de jeu vidéo tactique, style Wakfu/Dofus : contours nets, couleurs vives
et saturées, ombrage cel-shading simple, rendu propre et lisible en petit. Vue de face légèrement
en plongée (3/4). Image carrée **1024 × 1024**.

## Fonds = clé chroma

| Fond | Usage | Retrait |
|---|---|---|
| Magenta uni `#FF00FF` (exact, normalisé après génération) | éléments « solides » posés au sol ou projetés | clé sur `#FF00FF` |
| Noir pur `#000000` | effets lumineux (feu, foudre, eau, glyphe) | clé sur noir / additif |

## Planches

| Fichier | Élément | Sorts concernés | Fond |
|---|---|---|---|
| `rocher.png` | gros rocher massif, arêtes taillées, gris-brun, veines ambrées lumineuses, mousses | Avalanche, Éboulement, Fracas des montagnes | magenta |
| `eclats_roche.png` | six petits fragments de roche gris-brun, formes différentes, bien espacés | Avalanche, Éboulement, Fracas des montagnes (impact) | magenta |
| `plante_carnivore_bouton.png` | plante carnivore en bouton fermé, tige verte épaisse (image A) | Étreinte végétale, Ronces mortelles | magenta |
| `plante_carnivore_ouverte.png` | même plante, gueule grande ouverte, dents blanches, intérieur rose-rouge, feuilles à épines (image B) | Étreinte végétale, Ronces mortelles | magenta |
| `plante_carnivore_fermee.png` | même plante, gueule refermée en train de croquer (image C) — **à vérifier : la gueule peut rester entrouverte, à corriger si besoin** | Étreinte végétale, Ronces mortelles | magenta |
| `ronces_racines.png` | enchevêtrement de racines et ronces épineuses jaillissant vers le haut, brun / vert foncé, épines claires | Racine, Racines étrangleuses | magenta |
| `bouclier_lance.png` | bouclier rond de guerrier vu de face, métal bleu acier, bordure dorée, emblème de montagne | Lancer de bouclier | magenta |
| `vague_eau.png` | vague déferlante vue de côté, crête d'écume blanche enroulée, eau turquoise translucide | sorts d'eau / Marées | noir |
| `eclairs.png` | trois éclairs verticaux distincts, bleu-blanc électrique, ramifications fines, halo bleu | Éclair, Éclair en chaîne, Foudre, Foudre céleste | noir |
| `explosion_flash.png` | flash d'explosion blanc-jaune en étoile (image A) | Explosion, Tir explosif, bombes de l'Artificier | noir |
| `explosion_feu.png` | boule de feu orange/jaune, flammes tourbillonnantes (image B) | idem | noir |
| `explosion_fumee.png` | nuage de fumée gris foncé, quelques braises orange (image C) | idem | noir |
| `meteore.png` | boule de roche en fusion, traînée de feu orange vers le haut à droite | Météore, Boule de feu | noir |
| `pique_cristal.png` | groupe de cristaux pointus d'ambre lumineux jaillissant du sol, lueur dorée interne | Pointe de roc, Lance de cristal, Colonne d'ambre | magenta |
| `glyphe_magique.png` | cercle magique runique vu exactement de dessus, lignes blanches lumineuses, symétrique | glyphes du Géomancien, du Chasseur, de l'Assassin | noir |

## Prompts utilisés ( bloc commun )

> Cartoon tactical video game illustration in the style of Wakfu/Dofus: clean bold outlines,
> vibrant saturated colors, simple cel-shading, crisp and readable at small size. Slight top-down
> 3/4 front view. A single element centered with wide margins all around. No text, no labels,
> no scenery, no ground shadow. Square image 1024x1024. Background: solid flat magenta #FF00FF
> (ou pure black #000000), no gradient, no texture.

La consigne propre à chaque élément (sujet) est décrite dans le tableau ci-dessus ; elle est ajoutée
au bloc commun pour régénérer une planche à l'identique.
