# 02 — Télégraphes des zones ennemies (boss et AoE)

## Objectif
Rendre les sorts de zone ennemis — et surtout les boss — **prévisibles** : la zone d'effet doit être
lisible AVANT l'impact, pour transformer les combats de boss en jeu de positionnement.

## État actuel
- `GridManager._play_cast` (2D) : la zone d'effet s'allume (`cn.flash = 1.0`) pendant le lancement.
- `IsoGridView` / `IsoSpellVfx` : mêmes familles d'effets, mais pas d'annonce préalable.
- Les sorts boss sont décrits par `Combat.boss_spells()` / `Combat.nation_boss_spells()` ; les zones
  par `Combat.zone_cells()` (formes déjà calculées).

## Périmètre proposé
- Marquer la zone cible (cases teintées « danger ») pendant l'animation de cast ennemie, avant
  l'arrivée du projectile / de l'impact.
- Pour les boss : possibilité d'un tour d'annonce (le sort est annoncé, la zone reste marquée, le
  sort part au tour suivant) — à choisir selon la difficulté ; ne s'applique qu'aux sorts de zone
  boss pour ne pas ralentir les combats ordinaires.
- Couleurs lisibles sur tous les décors, réutilisant le vocabulaire existant (flash de case,
  anneau au sol) ; rien ne masque les cibles.
- Réduire l'effet en qualité Économie (le marquage de zone reste, les fioritures partent).

## Garde-fous
- Aucun changement de dégâts ni de probabilité : pur affichage + éventuelle annonce de tour (règle
  à documenter dans `EQUILIBRAGE.md` si le tour d'annonce est retenu).
- IA inchangée en dehors de la séquence d'annonce.

## Vérifications
- `godot --headless --path prototype/zimut -s tests/test_iso_combat.gd tests/test_vfx_tactique.gd`
- Nouveau test : zone télégraphée == zone réellement frappée (même calcul `zone_cells`), en 2D et ISO.
