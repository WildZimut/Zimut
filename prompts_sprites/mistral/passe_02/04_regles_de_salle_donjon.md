# 04 — Règles de salle et relief visuel des donjons (incl. numéro de salle)

## Objectif
Donner du relief aux 4 salles d'un donjon, aujourd'hui identiques en gameplay (seuls le niveau des
ennemis, +6 % de dégâts par salle, et le nombre varient) ; et rendre **visible le numéro de la
salle** en cours d'expédition.

## État actuel
- `Dungeons.gd` : `ROOMS = 4`, `ROOM_NAMES = ["Vestibule", "Galerie", "Sanctuaire intérieur",
  "Salle du Gardien"]`, `ROOM_COUNT = [3, 4, 4, 4]`, `ROOM_POWER = [0.0, 6.0, 12.0, 0.0]`.
- `AdventureIso.gd` affiche déjà un toast à l'entrée : « 🏰 <donjon> — salle n/4 · <nom de salle> »
  (toast éphémère : à pérenniser).
- Le terrain de combat supporte déjà des règles par case : `Combat.TERRAIN_TILES`
  (eau : magie amplifiée / PM 2, herbes : couvert à distance, glace, brûlé via [terrain glace] /
  [terrain brule]).

## Périmètre proposé
- Une **règle de salle** par rang : ex. salle 1 neutre, salle 2 brume (−1 de portée de sorts),
  salle 3 sol glissant (PM entrée = 2, ou glace), salle 4 = antre du Gardien (thème du boss).
  Implémentation : terrain par défaut posé sur une partie du plateau au démarrage de la salle
  (réutiliser `TERRAIN_TILES` et la pose de terrain existante), ou modificateur global de salle
  dans `Dungeons.begin()` — à trancher à l'implémentation, sans nouvelle mécanique de calcul.
- **Numéro de salle toujours visible** pendant l'expédition : bannière/étiquette persistante dans
  le HUD (« Salle 2/4 — Galerie »), pas seulement le toast d'entrée ; aussi dans le popup de
  préparation et la fenêtre de résultat.
- La difficulté des paliers (`tier_top`, `FINAL_GAP`) n'est pas modifiée.

## Garde-fous
- Les valeurs de règle de salle doivent être affichées dans l'info-bulle de préparation (le joueur
  doit savoir AVANT de s'engager).
- Sauvegardes rétro-compatibles : salle sans règle définie = comportement actuel.
- Décor : cohérent avec `AdvIsoRoom` / `AdvIsoPiece` (la règle brume/hiver doit se voir).

## Vérifications
- `godot --headless --path prototype/zimut -s tests/test_donjon.gd tests/test_dungeon_salles.gd`
- Nouveau test : chaque salle applique sa règle, salle 4 la garde du boss, la progression
  sauvegardée reprend la règle de la salle reprise.
