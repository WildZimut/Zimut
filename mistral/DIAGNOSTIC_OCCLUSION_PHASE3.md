# Phase 3 — Diagnostic occlusion et disparition des personnages

Diagnostic réalisé le 23 décembre 2026 sur la branche `zimut-2.0` à jour (head auditée : merge de la
[#645](https://github.com/WildZimut/Zimut/pull/645), `44da0912`), avec les correctifs sol plat
[#632](https://github.com/WildZimut/Zimut/pull/632) (fusionné) et tabliers de pont
[#644](https://github.com/WildZimut/Zimut/pull/644) (fusionné). Cette consignation répond à
[PHASE_03.md](PHASE_03.md) : reproduction sur build courant, cause démontrée, aucun correctif rouvert
sans preuve. Les vidéos `Zimut~2/5/6.mp4` servent de signalements de diagnostic uniquement.

> **Addendum documentaire au head `516e3d03`.** #650 est désormais fusionnée (`97c88253`) et de nouvelles captures Charlie signalent une sortie de pont (`1000077394.jpg`) et une unité derrière un saule (`1000077395.jpg`). Ces images ne sont pas commitées et n’ont pas été reproduites pour cet addendum. Les mentions historiques de « build courant » ci-dessous se rapportent au head `44da0912` ; tout nouveau correctif exige une reproduction sur le head réel de la PR.

## 1. Méthode et environnement

- Godot 4.7.2 headless pour les tests, et rendu logiciel `xvfb-run + gl_compatibility` pour les captures
  (le headless ne produit pas de pixels). Captures à vitesse normale, caméra ISO par défaut.
- Scripts de reproduction commités : `tests/shot_pont_traversee.gd` (traversée de pont, deux sens,
  capture toutes les 0,25 s, positions loggées) ; les autres reproductions de cette session ont été
  menées avec des scripts équivalents non commités (positionnement `place_at` + captures).
- Vidéos de signalement : `mistral/assets/Zimut~2/5/6.mp4` (cf. [assets/info.md](assets/info.md)).
  Aucune de leurs images n'est utilisée comme preuve artistique ; les preuves sont des captures Zimut.

## 2. Catalogue des signalements

| # | Vidéo / instant | Symptôme signalé | Reproduction sur build courant | Cause démontrée | État |
|---|---|---|---|---|---|
| S1 | `Zimut~6` (Sylve, vue ISO) — personnages enfoncés dans l'herbe et près de l'arche ; `Zimut~5` (bord d'étang) | Personnes (héros, PNJ, figurant gris) à moitié enfouies, jambes coupées | Reproduit sur le build d'avant #632 : héros posé à `height_at` (±0,39 m mesuré) alors que le sol ISO est un plan à y = 0 ; PNJ/mobs posés par `cell_center` (même relief) | Décalage hauteur logique / sol affiché en vue ISO | **Corrigé** par [#632](https://github.com/WildZimut/pull/632) (sol plat ISO, `height_at` = 0 en vue ISO) ; validé en jeu par Charlie sur l'enfoncement ; PNJ de la Sylve mesurés à y = 0 et pleinement visibles sur le build courant |
| S2 | `Zimut~6` / `Zimut~5` — disparition aux entrées/sorties des ponts (et sur la moitié lointaine du tablier) | Héros invisible derrière l'image du pont à l'entrée et à la sortie | Reproduit in-engine (traversées aller/retour, captures 0,25 s) : héros masqué derrière le plan du tablier dès qu'il est côté opposé à la caméra | L'image du tablier est un plan vertical unique ; le biais de profondeur fixe existant (8 m, posé seulement sur le tablier) ne couvrait que la moitié proche (déficit réel mesuré : 3,7 à 10,5 m sur les 8 ponts Sylve + Brasier) | **Corrigé** par [#644](https://github.com/WildZimut/Zimut/pull/644) (plan de tablier mémorisé + biais adaptatif) ; validation appareil à consigner |
| S2b | Capture Charlie `1000077394.jpg` — extrémité inférieure d’un pont de la Sylve | Le personnage passerait encore derrière la sortie, entre les poteaux | **Non reproduit sur le head `814b1209`** : les 5 ponts de la Sylve parcourus dans les deux sens (héros + Gligli, 180 captures à 0,25 s) ; biais adaptatif actif sur chaque case de tablier (3,2 à 11,0 m mesurés) ; héros et Gligli pleinement visibles aux deux entrées, au milieu et aux deux sorties de chaque pont (vérifié visuellement sur b0/b2/b3/b4) | Les captures Charlie semblent antérieures à #644/#650 (build à confirmer) ; aucune régression constatée | **Non reproduit sur le build courant** — si l'effet réapparaît en jeu, re-signaler avec sauvegarde, pont, sens et instant |
| S3 | Traversée de pont avec Gligli (`tests/shot_pont_traversee.gd`, capture `aller_05`) | Gligli suit le héros d'une case derrière : invisible sur la moitié lointaine du tablier | **Reproduit sur le head `44da0912`, avant #650** : Gligli sur la case (61, 18) du tablier, complètement invisible (`aller_05`), le héros au même instant étant pleinement visible | Même plan de tablier que S2 : le Sprite3D du compagnon (`Adv3DSpriteActor`) n'a pas de biais de profondeur ; l'ajourage du décor ne le concerne pas non plus | **Corrigé** par [#650](https://github.com/WildZimut/Zimut/pull/650), merge `97c88253` ; validation appareil distincte et nouveau signalement S2b à reproduire |
| S4 | `Zimut~2` — combat Tactique (plateau enneigé, boss Rochebrute des Cimes, t ≈ 4–6 s et 16–18 s) | Boss et chevalier « enfoncés / coupés par le bord du plateau » | **Non reproduit** : réexamen à vitesse normale (t = 4,5, 5, 16,5 et 17 s) — pieds et bases des trois combattants posés sur les dalles, aucune coupure stable ; les drapeaux initiaux venaient d'échantillonnages basse résolution (recouvrement isométrique du bord avant du plateau) | Non établie — aucun enfoncement stable | **Non reproduit** — à re-signaler avec l'instant précis (timestamp) si l'effet reste visible en jeu |
| S5 | PNJ/creatures masqués par le décor (herbes, arche, buissons) | Jambes ou corps de PNJ cachés par le décor devant eux | **Non reproduit** sur les 6 PNJ de la Sylve (spots dégagés, pleinement visibles) ; piste structurelle identifiée : l'ajourage du décor ne reçoit qu'un focus (le héros, `AdventureIso.gd` appel `set_focus(explorer.position)`) — PNJ, mobs et figurants ne sont pas dégagés par le décor | Piste structurelle, non démontrée en jeu | **Piste consignée** — ne pas corriger sans reproduction ; le mécanisme `set_foci` (jusqu'à 8 points, déjà utilisé en combat) est la voie de correction si reproduit |
| S5b | Capture Charlie `1000077395.jpg` — unité derrière le feuillage d’un saule | Une partie de l’unité est masquée ; le texte voisin « Arak'na · niv. 4 » impose de vérifier s’il s’agit d’un PNJ, d’un compagnon ou d’une créature | **Non reproduit sur le head `814b1209`** : l'étiquette « Araknéa · niv. 4 » est le libellé de carte d'un groupe de mobs (`AdventureIso.gd` : `label.split("·")[-1]` + `· niv.`) ; inventaire complet exécuté (`tests/diag_sylve_unites.gd`) : 72 unités (6 PNJ de quête, 20 habitants dont le mouton, 46 groupes), 68 captures individuelles ; distances mesurées au grand feuillage côté caméra — mobs ≥ 4,28 m (canopée non couvrante, vérifié aux zooms 13,5 et 20), habitants ≥ 16,68 m (800 échantillons de mouvement), PNJ 6/6 pleinement visibles | Les règles de placement actuelles (`_mob_spot_clear`, spots des habitants et PNJ) tiennent les unités à l'écart du feuillage ; la capture Charlie est cohérente avec un build antérieur ou une variante/sauvegarde précise | **Non reproduit sur le build courant** — re-signaler avec sauvegarde et case si encore visible ; correction localisée (placement ou focus via `set_foci`), jamais de biais global ni d'augmentation du plafond de 8 sans mesure Android |
| S6 | Capture Charlie `1000077392.jpg` — composition de la carte (chemins, portails/ruines, stèle, plans d'eau) | Trois portails/ruines semblables proches ; lecture des points de repère à clarifier | **Audit programmatique exécuté** : accès et collisions verts (`test_adventure_mode_isolation`, `test_iso_ponts`, `test_sylve_settlements`, `test_villager_route` — 0 échec sur `814b1209`) ; ancrage au sol couvert par le sol plat #632 et les poses testées | La capture n'est pas disponible dans la session de diagnostic : les éléments exacts (cases, familles `site#`/`ruines`) ne peuvent pas être localisés | **Partiellement bloqué sur la capture** — les retouches localisées de composition (répétitions, hiérarchie des repères) se tranchent sur aperçus avec Charlie, case par case ; ne pas régénérer la carte |

## 3. Protocoles reproductibles

Traversée de pont (S2/S3), depuis `prototype/zimut` :

```bash
xvfb-run -a -s "-screen 0 1920x1080x24" godot --display-driver x11 --rendering-method \
  gl_compatibility --resolution 1920x864 --path . -s tests/shot_pont_traversee.gd -- /tmp/pont_diag
```

Produit `aller_00..20.png` et `retour_00..20.png` (Sylve, pont `[(61, 18), (62, 18)]`, sens aller puis
retour) et les positions héros/Gligli toutes les 0,25 s. **Résultat historique sur `44da0912`** : héros pleinement visible
sur tout le tablier (S2 corrigé) ; Gligli invisible sur la moitié lointaine (`aller_05`) avant #650. Ne pas présenter cette
sortie comme un test du head actuel. Pour S2b, rejouer le protocole sur le build de la PR et comparer héros et Gligli aux
entrées, au milieu et surtout aux deux sorties.

Contrat sol plat (S1), headless :

```bash
godot --headless -s tests/test_iso_sol_plat.gd --path .
godot --headless -s tests/test_iso_ponts.gd --path .   # tabliers S2 : plans et couverture du déficit
```

## 4. Reste à faire (lots indépendants, une PR chacun)

1. **S2b — sortie de pont** : exécuté sur le head `814b1209` (voir §6) — non reproduit ; re-signaler avec
   sauvegarde, pont, sens et instant si l'effet réapparaît en jeu.
2. **S4** : à re-signaler avec timestamp si l'effet reste visible en jeu ; ne pas corriger sans reproduction.
3. **S5b — unité derrière le saule** : exécuté (inventaire complet, §6) — non reproduit sur le head courant ;
   re-signaler avec sauvegarde et case ; correction localisée seulement.
4. **S6 — composition de la Sylve** : accès/collisions/ancrage vérifiés (tests verts) ; les retouches de
   composition (répétitions de portails/ruines, hiérarchie des repères) attendent la capture Charlie ou
   une sauvegarde de reproduction, puis aperçus localisés avant intégration.
5. **Donjons** : la salle pilote doit être choisie avec Charlie ([RECETTE_DONJON.md](../docs/zimut2/phase3/RECETTE_DONJON.md),
   scénarios D1–D8) avant toute PR de thème ; le plafond de huit foci n'est modifié ni sans reproduction ni sans mesure Android.
6. **Zone pilote Sylve et charte des nations** : chantiers suivants de la phase 3 (aperçus avant généralisation).

## 5. Limites

- Aucune mesure Android dans cette session (pas d'appareil) : le coût du biais de profondeur adaptatif
  (une écriture d'uniform par image) reste à mesurer sur APK selon le protocole de la charte.
- La validation sur appareil reste distincte : S1 validé en jeu pour l'enfoncement ; S2 et S3/#650 conservent leurs validations appareil à consigner ; S2b et S5b, exécutés sur le head courant (§6), n'ont pas reproduit les signalements — leurs validations appareil restent à faire avec les captures de Charlie sous la main.
- Les captures historiques et celles fournies par Charlie restent hors dépôt. L’addendum n’a exécuté aucun test ni rendu ; le protocole commité (`tests/shot_pont_traversee.gd`) et les nouvelles captures Zimut devront fournir les preuves sur le build de chaque PR d’implémentation.

## 6. Recette Sylve du 23 décembre — exécution sur le head `814b1209`

### S2b — les cinq ponts de la Sylve, deux sens, héros + Gligli

- Protocole : `tests/shot_pont_traversee.gd` étendu à la boucle des 5 ponts (`b0` à `b4`), traversées
  aller puis retour, 18 captures de 0,25 s par sens (180 captures), positions et biais loggés.
- Résultats : biais adaptatif (#644) actif sur **chaque case de tablier** des cinq ponts, dans les deux
  sens (valeurs mesurées 3,24 à 10,99 m) ; Gligli (#650) visible derrière le héros sur toute la
  traversée ; sorties vérifiées visuellement (dernière case de tablier et première case de berge) sur
  b0 (deux sens), b2, b3 et b4 : héros et Gligli pleinement visibles, ponts rendus normalement.
- Aucune lévitation, aucun saut de caméra, aucun décalage case logique / position visible constaté.

### S5b — inventaire et visibilité des unités de la Sylve

- Protocole commité : `tests/diag_sylve_unites.gd` (inventaire dynamique, marge au grand feuillage,
  captures individuelles depuis la caméra standard).
- Inventaire du head `814b1209` : **72 unités** — 6 PNJ de quête (1 modèle 3D Druide + 5 sprites),
  20 habitants dont 1 mouton (5 villages), 46 groupes de mobs. Toutes posées à y = 0 (sol plat #632).
- Grand feuillage suivi (saules, arbres, sapins construits) : 3 588 instances. Distances minimales
  côté caméra : mob 4,28 m d'un saule (canope vérifiée non couvrante aux zooms 13,5 et 20),
  habitant 16,68 m (800 échantillons de déplacement sur 20 s), PNJ spots dégagés (6/6 pleinement
  visibles, nom et marqueur lisibles).
- Conclusion : le masquage par le feuillage ne se reproduit pas sur le build courant ; le placement
  (`_mob_spot_clear`, spots des habitants, cases réservées des PNJ) tient les unités à l'écart.
  L'étiquette « Araknéa · niv. 4 » de la capture est le libellé de carte d'un groupe de mobs.

### S6 — intégration de la carte

- Accès, collisions, franchissements : `test_adventure_mode_isolation`, `test_iso_ponts`,
  `test_sylve_settlements`, `test_villager_route` — tous verts sur `814b1209` (0 échec).
- Ancrage au sol : couvert par le sol plat #632 et les poses testées (#638, P7) ; aucune unité ni
  bâtisse en lévitation constatée dans les captures de cette session.
- Composition et répétitions (portails/ruines semblables de la capture) : la capture `1000077392.jpg`
  n'étant pas disponible dans la session, les éléments ne peuvent pas être localisés ; à trancher
  sur aperçus localisés avec Charlie, sans régénération de la carte.
