# V153 — P7, premier lot : villages vivants (comportements, discussions, sentiers, lanternes, LOD)

Phase P7 « Villages, bâtiments et PNJ vivants » — premier lot fonctionnel, en mode Aventure ISO.
Les villages ne sont plus seulement des points d'accès aux fonctionnalités : les habitants vivent,
travaillent, se reposent et discutent, et les villages appartiennent au paysage.

## 1. Comportements autonomes (`scripts/adventure_iso/AdvIsoVillagerLife.gd`)

Nouveau moteur, statique et sans rendu (testé headless) : la scène propose les postes, le moteur décide.

- **Métiers** : forgeron, herboriste, pêcheur, cultivateur, garde — chacun avec ses pondérations de
  comportement (le forgeron travaille, le pêcheur se repose au bord de l'eau, le garde ronde) et ses
  répliques de travail, de repos et de discussion.
- **Comportements combinables, durées variables** : flâner (2–6 s), travailler près d'une bâtisse
  (5–10 s), se reposer au bord de l'eau quand la carte en a (7–14 s), pause (1,5–4 s). Un poste occupé
  ou bloqué retombe en flânerie.
- **Observation** : un habitant au repos qui voit le héros passer à moins de 7 m se tourne vers lui
  (1,6–3,2 s) — même convention de retournement que les déplacements (droite de l'écran = x − z > 0).
- **Geste du métier** : pendant le travail, le sprite pivote en va-et-vient doux autour de la caméra
  (±0,10 rad), sans nouvelle ressource graphique ; les 12 poses de l'archive graphique serviront aux
  animations complètes (P7.3, lot suivant).
- La scène (AdventureIso) valide chaque poste avec sa marche fine (objets posés, ponts, quais) —
  le moteur propose, la scène dispose. Tirages déterministes par carte : le même habitant retrouve le
  même métier et le même prénom d'une partie à l'autre.

## 2. Discussions avec les habitants (`scripts/adventure_iso/AdventureIso.gd`)

- Toucher un habitant (ou le mouton) y amène le héros ; arrivé à côté, une fenêtre de dialogue
  s'ouvre : prénom · métier, une réplique, boutons « Discuter » (autre réplique, en bulle au-dessus
  de l'habitant) et « Quitter ». Le mouton bêle et rappelle qu'il n'a pas encore de métier.
- Les accès existants (forge, inventaire, quêtes, PNJ donneurs de quêtes) ne changent pas ; les
  services des artisans (voir les équipements chez le forgeron, etc.) s'y grefferont progressivement.

## 3. Intégration paysagère (`scripts/adventure_iso/AdvIsoWorld.gd`)

- **Sentiers de village** (`_village_stubs`) : les bâtisses proches d'un lieu rejoignent le réseau de
  sentiers par un petit chemin en L (6 bâtisses par lieu au plus, 5 cases par raccord, déterministe :
  la parité de la bâtisse alterne le sens du coude). Les cases ajoutées sont dessinées comme sentier,
  évitées par le décor, exclues du placement des PNJ ; jamais à travers l'eau, une bâtisse, un lieu,
  une porte, un quai ou un pont. Îles en tuiles seulement : l'île peinte du Brasier garde son
  illustration.
- **Lanternes de village** (`_village_lanterns`) : en suivant les cases de sentier de chaque village
  (du centre vers la périphérie), une lanterne est posée sur une case voisine libre tous les 4 cas de
  sentier (5 par village au plus), jamais sur le sentier lui-même — famille « plaza » de la Nation.

## 4. Optimisation Android (P7.7, coordonné avec le P1)

- Habitants hors écran : plus aucun calcul (test de frustum de la caméra).
- Habitants à plus de 20 m du héros : comportements mis à jour toutes les 0,35 s, le déplacement
  rattrapant le temps écoulé en un pas (rendu inchangé, calcul espacé).
- Qualité Économie (`GfxQuality.low()`) : 0,6 s d'intervalle au loin et 3 figurants par village
  au lieu de 4.

## Tests

- `test_p7_villages` (inscrit à la CI) : métiers complets et tirés, comportements valides et biaisés
  par le métier (le forgeron travaille plus qu'il ne flâne, le pêcheur se repose plus qu'il ne
  travaille), repli en flânerie sans poste, durées variables et bornées, postes de travail et de repos
  sur terrain synthétique et sur la Sylve réelle, LOD, côté de l'observation, raccords de sentiers
  (aucun à travers l'eau, une bâtisse ou un lieu), lanternes à côté du sentier.
