# Index des planches de sprites livrées (lot Mistral)

Toutes les planches sont des **fichiers PNG binaires** (jamais texte/base64), vérifiées à la livraison :
- planches carrées : PNG **2048 × 2048 RGB**, fond blanc pur
- ponts : PNG **1024 × 640 RGBA**, fond transparent
- PNJ : PNG **2048 × 2048 RGB**, fond uni exact par nation (découpe facilitée)

Style commun : cartoon saturé façon Wakfu / Dofus Touch (inspiré des captures `Examples/set2`),
contour brun foncé #4A3226, vue isométrique 2:1 (30°), lumière dorée haut-gauche, un objet par case,
rien ne déborde, pas de texte.

Nations (10) : sylvestre, brasier, brumes, cimes, vents, ombres, sables, marees, cristaux, rouages.

| Répertoire | Nb | Format | Contenu |
|---|---|---|---|
| `sols/` | 10 | 2048×2048 | tuiles de sol par nation |
| `decors_wk/` | 52 | 2048×2048 | sols 4×4, végétation 5×5, éléments 5×5 + v3 (végétation_v3, village, grands_batiments, sites, donjons) |
| `batiments/` | 51 | 2048×2048 | 10 nations × 5 planches (habitations, artisans, places, eau, accessoires) + `fete_foraine.png` — version v3 saturée cartoon |
| `ponts/` | 30 | 1024×640 RGBA | 3 variantes par nation (bois, pierre, passerelle), diagonale « \ » fixe, 4 cases × 1, extrémités à plat, sans eau ni ombre |
| `portails/` | 10 | 2048×2048 | portails inter-nations, grille 2×2 : extérieur nation, intérieur eau façon Stargate |
| `elevation/` | 10 | 2048×2048 | relief 5×5 (bords, coins, plateau, pentes, escalier, fosse, puits, chute, éboulis, piton, pont naturel, talus) par nation |
| `pnj/` | 10 | 2048×2048 fond uni | 30 PNJ par nation en grille 5×6, fond uni : sylvestre #7CB342, brasier #E07B39, brumes #8E7CA8, cimes #7FB3D5, vents #90CAF9, ombres #7B5EA7, sables #E3B65B, marees #4ECDC4, cristaux #8C9ED9, rouages #B8653A |
| `chateaux/` | 10 | 2048×2048 | 16 pièces de château par nation (donjon, tours, hourd, chapelle, puits…) |
| `murailles/` | 10 | 2048×2048 | 16 pièces de murailles (segments, tours, bastion, herse, fossé sec, pont fixe…) |
| `ponts_levis/` | 10 | 2048×2048 | 16 mécanismes (pont-levis abaissé/45°/vertical, chaînes, herse, treuil, contrepoids…) |
| `marches/` | 10 | 2048×2048 | 16 étals/accessoires de marché (fruits, poisson, armes, tente, chariot, forge ambulante…) |

**Total : 203 planches PNG.**

Corrections notables : `batiments/rouages_places.png` refaite en grille 4×4 stricte (16 objets tous
différents, aucune maison) selon la fiche `mistral/batiments/rouages.md`.
