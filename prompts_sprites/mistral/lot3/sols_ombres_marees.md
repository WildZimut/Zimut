# Lot 3 — Sols plus homogènes : Ombres et Marées

Deux planches de sol à refaire (même ordre, même chemin : elles remplacent les actuelles). Joindre la planche actuelle de la Nation et `prompts_sprites/sols/sylvestre_tuiles_copie.jpg` (référence d'homogénéité).

## Nécropole d'Ombre — `prompts_sprites/sols/ombres_tuiles.png`

### Style commun

```
Planche de sprites pour un jeu vidéo isométrique 2D, style Wakfu / Dofus (Ankama) : dessin vectoriel
cel-shading, contour fin brun foncé régulier, aplats nets avec 2 à 3 teintes par surface, aucun grain,
aucun coup de pinceau visible. Couleurs vives et saturées, détails charmants, silhouettes variées et
reconnaissables. Lumière venant du haut à gauche. Vue isométrique 2:1 (caméra plongeante à 30°),
objets vus de 3/4 face. Même style et même finition que les planches de la Sylve jointes en référence
(prompts_sprites/decors_wk/sylvestre_*.png et prompts_sprites/sols/sylvestre_tuiles_copie.jpg).
Nation : Nécropole d'Ombre — nécropole féérique plutôt qu'effrayante : pierre violette, lueurs magiques, arbres aux feuillages pourpres, lanternes spectrales, corbeaux.
Palette dominante : violet, pourpre, bleu nuit, vert spectral lumineux, gris pierre, touches d'or.
```

### Prompt

```
Correction de prompts_sprites/sols/ombres_tuiles.png. Les tuiles actuelles ont un dégradé de lumière d'un coin à l'autre et des stries : une fois répétées au sol elles forment des rayures en diagonale.

Chaque tuile est un losange isométrique 2:1 parfait (largeur = 2 × hauteur), vu de dessus,
SANS épaisseur ni tranche, raccordable sans couture avec ses voisines.
TRÈS IMPORTANT pour cette nouvelle version :
- éclairage PARFAITEMENT uniforme sur toute la tuile : aucun dégradé, aucun coin plus clair ou plus sombre,
  aucun bord foncé ;
- aucun motif directionnel (pas de stries, de lignes, de planches ni de rayures diagonales) : seulement de
  petites touches réparties au hasard (brins, cailloux, fleurs) ;
- texture discrète et peu contrastée : vue de loin, chaque tuile doit paraître presque unie ;
- les herbes 1 à 3 sont trois violets TRÈS proches (même luminosité, seule la teinte varie un peu).
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille 4 × 4 (une tuile centrée par case),
tuiles séparées par au moins 60 px de blanc, pas d'ombre portée, pas de texte.
Ordre exact ligne par ligne, de gauche à droite.

1 herbe pourpre ; 2 herbe violette sombre ; 3 herbe lilas ; 4 herbe avec petites fleurs lumineuses ; 5 dalles de pierre violette ; 6 dalles violettes fissurées ; 7 dalles avec herbe pourpre ; 8 terre sombre ; 9 terre avec ossements polis (discrets) ; 10 sable gris ; 11 grandes dalles gravées ; 12 eau sombre lumineuse ; 13 eau avec reflets spectraux ; 14 herbe haute pourpre ; 15 seconde herbe haute ; 16 mousse luminescente.

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/sols/ombres_tuiles.png
```

## Côtes des Marées — `prompts_sprites/sols/marees_tuiles.png`

### Style commun

```
Planche de sprites pour un jeu vidéo isométrique 2D, style Wakfu / Dofus (Ankama) : dessin vectoriel
cel-shading, contour fin brun foncé régulier, aplats nets avec 2 à 3 teintes par surface, aucun grain,
aucun coup de pinceau visible. Couleurs vives et saturées, détails charmants, silhouettes variées et
reconnaissables. Lumière venant du haut à gauche. Vue isométrique 2:1 (caméra plongeante à 30°),
objets vus de 3/4 face. Même style et même finition que les planches de la Sylve jointes en référence
(prompts_sprites/decors_wk/sylvestre_*.png et prompts_sprites/sols/sylvestre_tuiles_copie.jpg).
Nation : Côtes des Marées — côte ensoleillée : plages, rochers, coquillages, phares, maisons de pêcheurs aux volets bleus, coraux.
Palette dominante : bleu océan, turquoise, sable clair, blanc chaux, corail, touches de rouge et jaune.
```

### Prompt

```
Correction de prompts_sprites/sols/marees_tuiles.png. Les tuiles actuelles mélangent des verts, des jaunes et des sables trop différents : au sol, cela fait un patchwork chargé.

Chaque tuile est un losange isométrique 2:1 parfait (largeur = 2 × hauteur), vu de dessus,
SANS épaisseur ni tranche, raccordable sans couture avec ses voisines.
TRÈS IMPORTANT pour cette nouvelle version :
- éclairage PARFAITEMENT uniforme sur toute la tuile : aucun dégradé, aucun coin plus clair ou plus sombre,
  aucun bord foncé ;
- aucun motif directionnel (pas de stries, de lignes, de planches ni de rayures diagonales) : seulement de
  petites touches réparties au hasard (brins, cailloux, fleurs) ;
- texture discrète et peu contrastée : vue de loin, chaque tuile doit paraître presque unie ;
- les herbes 1 à 4 sont un même vert doux de bord de mer (aucun jaune vif) ; le sable n'apparaît QUE dans les tuiles 8 à 10.
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille 4 × 4 (une tuile centrée par case),
tuiles séparées par au moins 60 px de blanc, pas d'ombre portée, pas de texte.
Ordre exact ligne par ligne, de gauche à droite.

1 herbe des dunes ; 2 herbe littorale ; 3 herbe claire ; 4 herbe avec petites fleurs ; 5 pavés clairs du port ; 6 pavés usés ; 7 pavés avec algues ; 8 sable humide ; 9 sable avec galets ; 10 sable clair ; 11 grandes dalles de quai ; 12 eau turquoise ; 13 eau avec écume ; 14 oyats denses ; 15 seconds oyats ; 16 rocher couvert d'algues.

Envoi sur GitHub (dépôt WildZimut/Zimut, branche main) : fichier image BINAIRE (envoi de fichier,
jamais en contenu texte ni en base64), après avoir vérifié qu'il s'ouvre comme un PNG valide de 2048 × 2048.
Chemin : prompts_sprites/sols/marees_tuiles.png
```
