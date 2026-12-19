# V154 — P7, deuxième lot : ambiance sonore localisée des villages

Phase P7 « Villages, bâtiments et PNJ vivants » — deuxième lot, en mode Aventure ISO.
Les villages s'entendent maintenant comme ils se voient : chaque village porte quelques sources
sonores posées dans le monde, à l'écoute de la distance qui sépare le héros de chacune.

## 1. Sources localisées (`scripts/adventure_iso/AdvIsoVillageSound.gd`)

Nouveau moteur, statique et sans rendu (testé headless) : il propose les sources et le rythme,
la scène crée les joueurs 3D et valide chaque case avec sa marche fine — le moteur propose, la
scène dispose. Tout est synthétisé par code (aucun fichier audio, même famille que `Sfx.gd`).

- **« vie »** : le brouhaha doux du village, une boucle continue posée au centre (nappe de quelques
  voix graves, tremolo lent).
- **« eau »** : le bruit de la rivière, une boucle posée au bord de l'eau quand la carte en a
  (souffle filtré, gonflé d'une houle lente).
- **« forge »** : les coups d'enclume près d'une bâtisse, en séries saccadées (0,8–1,6 s entre deux
  coups) avec parfois une vraie pause — le forgeron reprend son souffle.
- **« moutons »** : un bêlement de temps en temps près du mouton du village (7–15 s) ; toucher le
  mouton le fait bêler sur-le-champ.

Les boucles sont refermées sur elles-mêmes (fondu début/fin) : aucune couture ne claque.

## 2. Audition et économie (P7.7, coordonné avec le P1)

- Plein volume à moins de 7 m du héros, plus rien au-delà de 26 m : une source hors d'audition est
  arrêtée, aucun nœud ne joue. La scène suit les sources toutes les 0,3 s (0,6 s en Économie).
- Le réglage « Sons » coupe toutes les sources ; l'atténuation et la stéréo viennent de l'audio 3D
  (le joueur écoute depuis la caméra, comme il regarde).

## Tests

- `test_p7_sons` (inscrit à la CI) : atténuation monotone et bornée, sources des quatre familles
  posées juste sur un terrain synthétique (vie au centre, forge près d'une bâtisse, eau au bord de
  l'eau, moutons près du mouton), tirage déterministe, sources du terrain réel (la Sylve) dans la
  zone et sur des cases libres, rythmes bornés (forge saccadée avec pauses, moutons espacés, boucles
  continues), flux synthétisés (boucles refermées, frappes sèches 16 bits à 22 050 Hz).
