# Combats de donjon dans une salle intérieure (arène = décor)

Objectif : les quatre salles d'un donjon de Nation du mode Aventure ne se jouent plus « sur la carte, à
l'endroit de la rencontre » mais **dans la salle intérieure du château ou du donjon**. Comme partout en
Aventure, le décor *est* l'aire de combat ; une fois la salle nettoyée, un portail s'allume dans la porte du
fond et mène à la salle suivante.

## Ce qui existe déjà

| Élément | Où |
|---|---|
| Salle courante d'un donjon (1..4), noms, difficulté | `prototype/zimut/scripts/Dungeons.gd` (`ROOMS`, `ROOM_NAMES`, `current_room`, `begin`, `win_room`) |
| Numéro de salle du combat en cours (0 hors donjon) | `prototype/zimut/scripts/GameManager.gd:617` (`fight_dungeon_room`) |
| Arène découpée sur la carte + contraste du plateau | `prototype/zimut/scripts/adventure_iso/IsoCombat.gd` (`pending`, `layout`, `show_arena`) |
| Décors de fortification déjà en jeu (château, muraille, pont-levis, portail) | `prototype/zimut/scripts/adventure_iso/AdvIsoWorld.gd` (familles `chateau`, `muraille`, `levi`, portails) |
| Avancement de l'expédition à la victoire | `prototype/zimut/scripts/ProgressionManager.gd:2724` (`Dungeons.win_room`) |
| Planches des salles | `prompts_sprites/interieurs/` + `tools/planches_salles.py` |

## L'arène de salle

Une planche `interieurs/<nation>_salles_<type>.png` donne quatre salles en 2 × 2. Après découpe
(`tools/planches_salles.py`), chaque salle est une image carrée **gardée entière** :

```
prototype/zimut/assets/sprites/decor/salles/<nation>/<chateau|donjon>/salle_1..4.png
prototype/zimut/assets/sprites/decor/salles/<nation>/<chateau|donjon>/salles.json
```

`salles.json` porte la géométrie verrouillée du prompt, en fractions de la case : `floor` (les quatre coins du
losange de sol), `arena` (l'ellipse laissée vide), `portal` (la porte du coin haut), `grid` (12 cases de
large), `roles` (les quatre salles). La projection est celle du mode Iso : vue orthographique, lacet 45°,
inclinaison telle que le losange 2:1 du sol corresponde aux quatre coins déclarés — même principe que
`paint` d'une île peinte (`prototype/zimut/tools/painted_biome.py`).

Conséquences, identiques aux combats sur la carte :

- la grille de combat est posée sur le losange de sol, bornée par les quatre coins (`grid` cases de large) ;
- les murs arrière et les accessoires sont des obstacles (`arena_obstacles`), l'ellipse centrale reste libre ;
- le décor au-delà du losange est hors zone, et l'extérieur de la salle s'assombrit (contraste `iso_arena`
  déjà en place), donc la salle se lit comme un plateau, pas comme une vignette.

## Le portail de fin de salle

1. La porte du coin haut est **peinte fermée** dans les quatre salles (aucune lueur) : aucune image à changer
   selon l'état de la salle.
2. À la victoire (`ProgressionManager._dungeon_victory` → `Dungeons.win_room`, qui avance déjà
   `current_room`), `IsoCombat` affiche le portail de la Nation — les images existent
   (`prompts_sprites/portails/`, famille lue par `AdvIsoWorld`), posées sur `salles.json.portal` — avec un
   halo et une animation d'allumage (~0,6 s), pendant que la fenêtre de résultat reste ouverte.
3. Cliquer le portail (ou la fenêtre de résultat) relance la scène de combat avec
   `Dungeons.current_room()` : on enchaîne directement sur la salle suivante, sans repasser par la carte.
   Après la 4e salle (Gardien vaincu), le portail ramène à la carte — l'expédition est terminée.
4. Si la planche de la Nation n'est pas encore livrée, on garde le comportement actuel (arène découpée sur la
   carte) : le portail n'apparaît pas, la fenêtre de résultat ramène à la carte comme aujourd'hui.

## Plan d'implémentation (quand les planches sont là)

1. `IsoCombat.pending` reçoit deux clés : `"room"` (1..4, 0 hors donjon) et `"dungeon"` (clé de donjon
   `Forêt`, `Forêt#1`…). `AdventureIso._go_combat` les remplit depuis `GameManager.fight_dungeon_room` et
   `Dungeons.pending_room`.
2. `IsoCombat._ready` : si `room > 0` **et** la salle existe sur le disque, construire l'arène de salle
   (`AdvIsoWorld.build_room(nation, type, salle)` + `layout_room(salles.json)`) au lieu de
   `AdvIsoWorld.build(zone_id)` ; sinon comportement actuel inchangé.
3. `AdvIsoWorld` : `build_room` pose le sol de la salle (plan texturé, projection du losange), les murs et
   accessoires en calques debout (même technique que les occluders d'une île peinte), et le fond de la case
   comme couleur d'ambiance.
4. `IsoCombat` : à la victoire, `_show_portal()` place le portail de la Nation sur `portal`, joue le halo, et
   `_next_room()` relance la scène de combat sur `Dungeons.current_room()` — ou revient à la carte si
   l'expédition est finie.

## Vérifications prévues

```bash
cd prototype/zimut
godot --headless --path . -s tests/test_iso_combat.gd          # arène de carte : non régressée
godot --headless --path . -s tests/test_dungeon_salles.gd      # salle : grille bornée, portail après victoire
```

Points de contrôle du test de salle : la grille tient dans les quatre coins de `salles.json`, les murs sont des
obstacles, aucun héros ne démarre dans un mur, le portail n'est pas actif avant la victoire et mène à la salle
suivante après, la 4e salle ramène à la carte.
