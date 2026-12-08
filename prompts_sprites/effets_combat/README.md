# Effets de combat — planches d'assets (1024 × 1024)

68 images carrées pour les visuels de combat. Chaque image contient **un seul élément centré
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
| Vert uni `#00FF00` (exact, normalisé après génération) | `pilier_pierre.png`, `banniere.png`, `obus.png` (objets sans aucune couleur verte ni magenta) | clé sur `#00FF00` |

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

## Vague 3

### A. Formes d'impact — BLANC pur lumineux sur fond NOIR (recolorées en jeu selon l'élément)

| Fichier | Forme | Fond |
|---|---|---|
| `impact_flamme.png` | éclat en langues de feu jaillissant du centre | noir |
| `impact_givre.png` | flocon de givre étoilé à six branches cristallines | noir |
| `impact_foudre.png` | étoile d'impact aux branches en zigzag électriques | noir |
| `impact_eclaboussure.png` | éclaboussure liquide avec gouttes projetées | noir |
| `impact_griffe.png` | trois griffures parallèles en diagonale, effilées aux extrémités | noir |
| `impact_croix.png` | croix lumineuse à 4 branches + halo rond au centre | noir |
| `impact_anneau.png` | onde de choc : anneau épais vu de face | noir |
| `impact_runes.png` | étoile hexagonale arcanique avec petites runes autour | noir |

### B. Effets par classe

| Fichier | Élément | Classe / sort | Fond |
|---|---|---|---|
| `dague.png` | dague de lancer de profil, horizontale, pointe à droite | Assassin | magenta |
| `fumee_ninja.png` | nuage de fumée violet-gris en boule compacte | Disparition (Ombre) | magenta |
| `marteau_geant.png` | énorme marteau de guerre pierre et métal, vu de face | Marteau du colosse | magenta |
| `banniere.png` | étendard rouge vif et or sur hampe en bois, qui flotte | Cri de guerre | **vert `#00FF00`** |
| `chaines.png` | boucle de chaînes métalliques en cercle | Entrave, immobilisation | magenta |
| `etoiles_etourdi.png` | couronne de petites étoiles jaunes en cercle (3/4) | Étourdissement | noir |
| `piege_loup.png` | piège à mâchoires métalliques ouvert, dents acérées (3/4) | Piège à loup | magenta |
| `portail_invocation.png` | portail magique vertical ovale, tourbillon violet/cyan | Invocations | noir |
| `pilier_pierre.png` | colonne de pierre grise taillée, runes ambrées, jaillissant du sol | Pilier, Muraille | **vert `#00FF00`** |
| `obus.png` | petit obus gris acier avec traînée de fumée grise, profil, pointe à droite, aucun sol | Tourelles | **vert `#00FF00`** |
| `engrenages.png` | cinq engrenages et boulons métalliques, bien séparés | Artificier | magenta |
| `plume_ange.png` | trois plumes blanches lumineuses dorées, bien séparées | Résurrection, Intervention divine | noir |
| `tornade.png` | tornade de vent gris-bleu, fine en bas / large en haut | Tempête, Ruée | magenta |
| `orbe_arcane.png` | sphère d'énergie arcanique violette à éclairs internes | projectiles magiques | noir |
| `fleche_buff.png` | trois flèches lumineuses dorées pointant vers le haut | renforcements | noir |
| `fleche_debuff.png` | trois flèches lumineuses violettes pointant vers le bas | affaiblissements | noir |

## Vague 4 — Icônes de statut (au-dessus de la tête, fond NOIR, affichage additif)

| Fichier | Statut | Sorts concernés | Fond |
|---|---|---|---|
| `coeur.png` | soin / régénération (rose-rouge lumineux) | Soin, Miracle, Régénération, Chant de vie | noir |
| `bouclier_icone.png` | buff défense (bouclier doré lumineux) | Protection, Armure de pierre, Barrière | noir |
| `fleche_cassee.png` | debuff attaque (flèche brisée vers le bas) | Intimidation, affaiblissements | noir |
| `poison_icone.png` | poison (goutte vert acide lumineuse) | Poison, Venin foudroyant, Nuée empoisonnée | noir |
| `saignement.png` | saignement (goutte de sang rouge lumineuse) | Hémorragie, Éviscération | noir |
| `etincelle_rage.png` | buff attaque / rage (étincelle orange) | Fureur de la nature, Cri de guerre offensif | noir |
| `chaine_icone.png` | entrave / immobilisation (maillons violets lumineux) | Entrave, Racines étrangleuses | noir |

## Vague 5 — Particules, trajectoire et telegraphs (pour le feeling d'impact façon Wakfu/Dofus)

| Fichier | Usage | Fond |
|---|---|---|
| `etincelle.png` | petite étoile à 4 branches (blanc, recolorable) — particule d'impact | noir |
| `fragment.png` | petit éclat triangulaire (blanc, recolorable) — débris d'impact | noir |
| `gouttelette.png` | petite goutte (blanc, recolorable) — éclaboussures | noir |
| `charge.png` | boule d'énergie tourbillonnante (blanc, recolorable) — anticipation du lancer | noir |
| `trainee.png` | comète avec longue traînée (blanc, recolorable) — trajectoire de projectile | noir |
| `zone_menace.png` | losange creux en contour blanc — telegraph de zone avant l'impact (overlay recolorable) | noir |
| `flash_plein_ecran.png` | grand flash étoilé blanc — coups critiques | noir |
| `aura_impact.png` | anneau lumineux avec cœur brillant (blanc, recolorable) — aura résiduelle autour de l'impact | noir |
| `onde_sol.png` | anneaux sismiques concentriques vus de dessus — AoE terrestres (Séisme, Cataclysme) | magenta |
| `poussiere_impact.png` | nuage de poussière et débris au sol — coups physiques | magenta |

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
