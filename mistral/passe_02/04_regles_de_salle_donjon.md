# 04 — Règles de salle de donjon + numéro de salle visible

## Objectif
Donner du relief aux 4 salles d'un donjon (aujourd'hui : niveau des ennemis, +6 % de dégâts par
salle et le nombre varient seulement) et rendre **toujours visible le numéro de la salle** en
cours d'expédition.

## État actuel (vérifié sur `zimut-2.0`)
- `Dungeons.gd` : `ROOMS = 4`, `ROOM_NAMES = ["Vestibule", "Galerie", "Sanctuaire intérieur",
  "Salle du Gardien"]`, `ROOM_COUNT = [3, 4, 4, 4]`, `ROOM_POWER = [0.0, 6.0, 12.0, 0.0]`.
- Toast éphémère à l'entrée : « 🏰 <donjon> — salle n/4 · <nom> » (`AdventureIso`).
- Le terrain de combat supporte déjà des règles par case (eau, herbes, glace, brûlé) et la
  mécanique d'annonce/attaque préparée existe (V484).
- 52 salles rendues et auditées visuellement : [passe_01/AUDIT_DECORS_DONJON.md](passe_01/AUDIT_DECORS_DONJON.md).

## Périmètre proposé
1. **Une règle par rang de salle** (ex. s1 neutre · s2 brume −1 portée · s3 sol glissant / PM 2 ·
   s4 antre du Gardien) posée via les terrains existants au démarrage de la salle, ou un
   modificateur de salle dans `Dungeons.begin()` — à trancher à l'implémentation, sans nouvelle
   mécanique de calcul.
2. **Numéro de salle permanent** dans le HUD pendant l'expédition (« Salle 2/4 — Galerie »), en
   plus du toast d'entrée ; aussi dans le popup de préparation et la fenêtre de résultat.
3. Cohérence décor : la règle doit se voir dans la salle (brume, givre…) — cf. audit des salles.

## Garde-fous
- Le joueur doit connaître la règle AVANT de s'engager (info-bulle de préparation).
- Sauvegardes rétro-compatibles : salle sans règle = comportement actuel.
- Paliers et `FINAL_GAP` inchangés ; toute valeur de règle nouvelle = décision chiffrée (phase 5).

## Vérifications
- `godot --headless -s tests/test_donjon.gd tests/test_dungeon_salles.gd`
- Nouveau test : chaque salle applique sa règle, reprise d'expédition garde la règle de la salle.
