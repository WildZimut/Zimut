# Initiative et ordre de jeu

Depuis la V478, l'**initiative** est une vraie caractéristique dérivée, lisible et jouable.

## Formule

```
initiative = Sagesse + Agilité / 2  (+ tirage de ± 10 au début du combat)
```

- la **Sagesse** donne le tempo : c'est la stat qui fait jouer en premier (elle servait déjà à la
  précision contre l'esquive, aux altérations et aux soins) ;
- l'**Agilité** compte pour moitié : un personnage agile n'est pas premier de droit, mais il remonte ;
- le tirage est **resserré à ± 10** (`StatEffects.INIT_RANDOM`, contre ± 25 avant la V478) : la stat
  pèse plus que le hasard.

Une seule source de vérité : `Combat.initiative(e)` (`scripts/Combat.gd`), utilisée par
`GameManager.start_battle`, par la fiche (`StatEffects`, ligne « Initiative ») et par les tests.

## Ordre de jeu

L'ordre est calculé **une fois** au début du combat (`GameManager.start_battle`) : `turn_order` est trié
par initiative décroissante, puis **figé** jusqu'à la fin. `advance_turn` ne fait qu'avancer l'index du
cycle et sauter les unités mortes : pas de re-tirage, pas de surprise, on peut planifier deux rounds à
l'avance. La frise du haut (`UIManager`) affiche cet ordre.

## Action « Attendre »

Une fois par round, l'unité active peut **attendre** (`GameManager.wait_turn`, raccourci `A`).

> **V494** — le bouton *ATTENDRE* a été retiré de l'interface : il faisait doublon avec la fin de tour.
> La mécanique reste dans le moteur (raccourci `A`, `can_wait()`), mais elle n'occupe plus la fiche.

Ce que fait l'attente :

- elle cède sa place à la prochaine unité vivante de la frise ;
- son tour revient juste après elle, avec ses PA/PM intacts (le tour n'est pas « terminé », il est
  décalé : aucun effet de fin de tour n'est déclenché) ;
- `waited_round` mémorise le round déjà utilisé, pour empêcher une seconde attente.

Cas d'usage : laisser l'ennemi s'avancer dans une zone préparée, laisser le soigneur jouer avant de
frapper, ou faire agir un héros après un allié qui vient d'ouvrir une ligne. C'est le levier tactique qui
manquait à la frise.

`GameManager.can_wait()` répond à la question (unité active, pas encore attendu ce round, une unité
vivante derrière soi).

## Vérifications

```bash
cd prototype/zimut
godot --headless --path . -s tests/test_initiative.gd
```

Le test vérifie la formule (Sagesse + Agilité/2), le tirage borné, le tri de la frise, l'effet réel de
« Attendre » (l'unité suivante joue, l'attente rejoue juste après) et le compteur « une fois par round ».
