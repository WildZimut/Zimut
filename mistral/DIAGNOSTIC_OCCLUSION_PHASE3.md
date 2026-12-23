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
| S2b | Capture Charlie `1000077394.jpg` — extrémité inférieure d’un pont de la Sylve | Le personnage passerait encore derrière la sortie, entre les poteaux | **Non reproduit pour cet addendum** : identifier pont, cases, sens, unité, build et caméra, puis rejouer les traversées héros + Gligli sur les ponts de la Sylve | Non établie ; ne pas présumer une régression de #644/#650 | **Nouveau signalement à reproduire** avant toute retouche ; protocole dans [RECETTE_SYLVE.md](../docs/zimut2/phase3/RECETTE_SYLVE.md) |
| S3 | Traversée de pont avec Gligli (`tests/shot_pont_traversee.gd`, capture `aller_05`) | Gligli suit le héros d'une case derrière : invisible sur la moitié lointaine du tablier | **Reproduit sur le head `44da0912`, avant #650** : Gligli sur la case (61, 18) du tablier, complètement invisible (`aller_05`), le héros au même instant étant pleinement visible | Même plan de tablier que S2 : le Sprite3D du compagnon (`Adv3DSpriteActor`) n'a pas de biais de profondeur ; l'ajourage du décor ne le concerne pas non plus | **Corrigé** par [#650](https://github.com/WildZimut/Zimut/pull/650), merge `97c88253` ; validation appareil distincte et nouveau signalement S2b à reproduire |
| S4 | `Zimut~2` — combat Tactique (plateau enneigé, boss Rochebrute des Cimes, t ≈ 4–6 s et 16–18 s) | Boss et chevalier « enfoncés / coupés par le bord du plateau » | **Non reproduit** : réexamen à vitesse normale (t = 4,5, 5, 16,5 et 17 s) — pieds et bases des trois combattants posés sur les dalles, aucune coupure stable ; les drapeaux initiaux venaient d'échantillonnages basse résolution (recouvrement isométrique du bord avant du plateau) | Non établie — aucun enfoncement stable | **Non reproduit** — à re-signaler avec l'instant précis (timestamp) si l'effet reste visible en jeu |
| S5 | PNJ/creatures masqués par le décor (herbes, arche, buissons) | Jambes ou corps de PNJ cachés par le décor devant eux | **Non reproduit** sur les 6 PNJ de la Sylve (spots dégagés, pleinement visibles) ; piste structurelle identifiée : l'ajourage du décor ne reçoit qu'un focus (le héros, `AdventureIso.gd` appel `set_focus(explorer.position)`) — PNJ, mobs et figurants ne sont pas dégagés par le décor | Piste structurelle, non démontrée en jeu | **Piste consignée** — ne pas corriger sans reproduction ; le mécanisme `set_foci` (jusqu'à 8 points, déjà utilisé en combat) est la voie de correction si reproduit |
| S5b | Capture Charlie `1000077395.jpg` — unité derrière le feuillage d’un saule | Une partie de l’unité est masquée ; le texte voisin « Arak'na · niv. 4 » impose de vérifier s’il s’agit d’un PNJ, d’un compagnon ou d’une créature | **Non reproduit pour cet addendum** : identifier l’unité et sa case, puis inventorier tous les PNJ réellement instanciés dans la Sylve et ses variantes avec la même caméra | Non établie ; le focus historique sur le seul héros est une piste, pas une cause démontrée pour cette capture | **Nouveau signalement à reproduire** ; correction localisée et mesure Android avant tout changement de focus ou de plafond |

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

1. **S2b — nouveau signalement de sortie de pont** : reproduire sur le head courant avec héros et Gligli, dans les deux
   sens et sur les ponts de la Sylve. Préserver #644/#650 ; ne proposer un correctif qu’après cause démontrée.
2. **S4** : à re-signaler avec timestamp si l'effet reste visible en jeu ; ne pas corriger sans reproduction.
3. **S5/S5b — PNJ et unité derrière le saule** : identifier l’unité de la capture, inventorier tous les PNJ de la Sylve et
   tester le focus réel. Une correction localisée par `AdvIsoWorld.set_foci` n’est envisagée qu’avec reproduction et mesure
   Android ; ne pas augmenter le plafond sans preuve.
4. **S6 — composition de la Sylve** : auditer intégration au sol, accès, collisions, échelle, répétitions et points de
   repère selon [RECETTE_SYLVE.md](../docs/zimut2/phase3/RECETTE_SYLVE.md), sans régénération globale.
5. **Zone pilote Sylve et charte des nations** : chantiers suivants de la phase 3 (aperçus avant généralisation).

## 5. Limites

- Aucune mesure Android dans cette session (pas d'appareil) : le coût du biais de profondeur adaptatif
  (une écriture d'uniform par image) reste à mesurer sur APK selon le protocole de la charte.
- La validation sur appareil reste distincte : S1 validé en jeu pour l'enfoncement ; S2 et S3/#650 conservent leurs validations appareil à consigner ; S2b, S5b et S6 sont de nouveaux signalements à reproduire et valider.
- Les captures historiques et celles fournies par Charlie restent hors dépôt. L’addendum n’a exécuté aucun test ni rendu ; le protocole commité (`tests/shot_pont_traversee.gd`) et les nouvelles captures Zimut devront fournir les preuves sur le build de chaque PR d’implémentation.
