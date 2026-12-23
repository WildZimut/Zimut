# Audit des décors de donjon — salles et effets d'ambiance

> Phase 3 — chantier « Donjons : décors, FX d'ambiance et visibilité ».
> Exécution de [`docs/zimut2/phase3/RECETTE_DONJON.md`](../docs/zimut2/phase3/RECETTE_DONJON.md)
> et [`docs/COMBATS_DONJON.md`](../docs/COMBATS_DONJON.md) en **lecture seule** : aucune
> modification de `AdvIsoRoom.gd`, `AdvIsoPiece.gd`, `AdvIsoDecor.gd` ni des graines, obstacles,
> portails et progression. Date : 23/12.

## 1. Méthode

- Rendu in-engine des **52 salles** (13 zones × salles 1 à 4, via
  `AdvIsoRoom.build(biome, "", room)`), caméra orthographique ISO du combat
  (size 21, tangage −30°, yaw `AdvIsoWorld.CAM_YAW`), moteur `gl_compatibility`
  sous écran virtuel 1920×864.
- Script commité et réutilisable : [`prototype/zimut/tests/shot_salles_audit.gd`](../prototype/zimut/tests/shot_salles_audit.gd)
  (`xvfb-run -a -s "-screen 0 1920x1080x24" godot --display-driver x11 --rendering-method gl_compatibility --resolution 1920x864 --path . -s tests/shot_salles_audit.gd -- <dossier>`).
- Vérification en tête (`godot --headless`) du comportement de `IsoGridView.focus_points()`.
- Aucune retouche code ; l'audit consigne, les défauts éventuels feront l'objet de PR
  indépendantes par thème (règle du README).

## 2. Vérification de la limite de focus (D3, partie logique)

`IsoGridView.focus_points()` (`IsoGridView.gd:2158`) plafonne à 8 points, l'unité active
d'abord (`focus_point()` → `game_manager.active_entity`), puis les vues dans l'ordre
d'insertion de `views` ; `AdvIsoWorld.set_foci()` (`AdvIsoWorld.gd:762`) borne également à 8
côté shader. Test en moteur avec 12 unités factices :

| Composition | Points rendus | Unité active en tête | Doublons |
|---|---|---|---|
| 12 unités distinctes | 8 | oui | 0 |
| 13 unités dont 2 empilées sur l'active | 8 | oui | 0 |

Conformité : le plafond 8 tient, aucune unité « consommée » en double. **Le plafond n'est pas
modifié** (consigne : pas de changement sans reproduction et mesure Android). Le volet
visuel de D3 (composition avec vraies invocations sur appareil) reste à faire en jeu.

## 3. Audit visuel des 52 salles (D5)

Constats par zone (planche de 4 salles s1–s4 chacune) :

| Zone | FX dominants (code `_fx`) | Verdict |
|---|---|---|
| Forêt | feuilles, lucioles | conforme — rien ne masque plateau ni portes ; ancrage et proportions OK |
| Montagne | rayons, rougeoiement | conforme ; s2 : pilier central masque partiellement 2–3 cases (obstacle volontaire, aucune porte bloquée) |
| Désert | sable volant, rayons | conforme ; s2 : ambiance sombre, contraste plus faible mais tracé lisible |
| Donjon (Roi Squelette) | brume, lucioles | conforme ; s2/s4 pénombre, tracé et portes lisibles |
| Brasier (volcan) | lave, braises | conforme ; s4 : lave très présente et éclat fort, cases restent lisibles — point de vigilance sur petit écran |
| Brumes (marais) | brume, lucioles | conforme — voiles en bordure de salle, opacité jouable, plateau dégagé |
| Marées (fonds marins) | bulles, poissons, rayons | conforme ; s3 très sombre (lisibilité réduite), s1/s4 FX nets sans masquage |
| Vents (sommet) | neige, nuages, rayons | conforme ; s4 : léger chevauchement visuel pics de glace / décor de fond, pas de z-fighting |
| Cristaux (géode) | éclats, reflets/prisme | conforme ; s3 : cristaux quasi absents (salle bibliothèque), s4 dense et lisible |
| Ombres (rituel) | voiles d'ombre, cercle rituel, particules | conforme ; s4 la plus sombre du set, encore jouable |
| Aimants | rayons, rougeoiement | conforme ; s1 obscurité un peu forte |
| Arènes | braises, fosses | conforme — fosses = trous intentionnels, lisibilité excellente |
| Rouages | vapeur, pièces | conforme — contrastes nets, rien ne flotte |

**Bilan global** : aucun masquage d'information de jeu (cases, portes, portails) constaté sur
les 52 salles ; meubles et obstacles bien ancrés au sol et proportionnés ; aucun z-fighting ni
objet flottant visible ; les voiles d'ombre et la brume restent en bordure de salle. Points de
vigilance mineurs (aucun bloquant, à re-vérifier sur appareil si un défaut est signalé) :
Brasier s4 (éclat de lave), Marées s3 et Ombres s4 (sombres), Désert s2 (contraste),
Montagne s2 (pilier sur cases), Vents s4 (chevauchement de fond).

## 4. État des scénarios D1–D8

| Scénario | État | Détail |
|---|---|---|
| D1 — contact | **non exécuté ici** | demande une partie en cours ; à couvrir en jeu sur la salle pilote |
| D2 — projectile/zone | **non exécuté ici** | idem |
| D3 — composition dense | **partiel : logique vérifiée en moteur** (section 2) ; volet visuel avec invocations en jeu restant |
| D4 — temps fort | **non exécuté ici** | critique/boss à observer en jeu |
| D5 — ambiance | **exécuté** : 52 salles rendues et auditées (section 3) |
| D6 — options | **non exécuté ici** | caméra de sort désactivée + qualité Économie/Haute/Ultra à basculer en jeu |
| D7 — circuit | **non exécuté ici** | entrée → victoire → portail → salle suivante → reprise de sauvegarde en jeu |
| D8 — Android | **non faisable hors appareil** | nécessite Charlie (appareil, FPS/frame-time p95, mémoire, draw calls) |

Aucune salle pilote n'ayant encore été désignée, D1/D2/D4/D6/D7 n'ont pas pu être exécutés ;
les 52 salles rendues peuvent servir de support de choix (une planche par zone est
regénérable avec le script de la section 1).

## 5. Blocages à lever avec Charlie

1. **Choix de la salle pilote** (protocole RECETTE_DONJON section 3) : à désigner avant les
   scénarios D1/D2/D4/D6/D7 en jeu.
2. **Captures et sauvegardes de Charlie** (S6 de la recette Sylve, identique en esprit ici) :
   nécessaires pour tout défaut encore signalé sur appareil (case, seed, screenshot).
3. **D8** : appareil Android requis pour les mesures.

## 6. Reste à faire

- Charlie choisit la salle pilote → exécution en jeu de D1/D2/D4/D6/D7 sur cette salle.
- D8 sur appareil.
- Le cas échéant, PR indépendantes par thème/défaut (règle du README), sans toucher aux
  six personnages 3D ni au plafond de focus sans reproduction + mesure Android.
