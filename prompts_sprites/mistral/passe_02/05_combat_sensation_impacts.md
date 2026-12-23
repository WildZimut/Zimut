# 05 — Combat : sensation et impacts (lancement, réception, effets)

## Objectif
Harmoniser et renforcer la « sensation » des combats dans les deux vues (tactique 2D et Aventure
ISO), sans toucher aux règles. Validé en bloc par le propriétaire.

## A — Lancement
- **Anticipation de la cible** : marquer la case cible (surbrillance) pendant l'animation de cast
  du héros ; `EntityView.impact_delay(gesture)` donne déjà le timing exact de l'impact.
- **Cast générique des ennemis** : `SpellFx.cast_profile()` ne s'applique qu'aux héros
  (`entity_type == "Player"`). Ajouter un profil générique par élément pour les ennemis / boss
  (montée + halo + charge), pour qu'aucun lanceur ne frappe « à froid ».

## B — Réception (parité 2D ← ISO)
- **Micro-recul directionnel en 2D** : `IsoGridView._play_damage` a `_knockback(v, att, amp)` ; la
  2D (`GridManager._play_damage`) n'a qu'un `hit_react`. Ajouter le recul (visuel uniquement, la
  case ne change pas), direction = attaquant → cible, amplitude selon `SpellFx.hit_weight` et crit.
- **Coup de caméra léger sur les coups lourds en 2D** (l'ISO a `cam_punch`).
- **Sons d'impact par élément** : `Sfx.play("hit"|"crit")` est générique ; dupliquer le principe de
  `IsoSpellVfx.STYLE_SFX` pour les impacts (feu, gel, foudre, poison…). Sons déjà synthétisés dans
  `Sfx.gd`.
- **DoT** : petit compteur visible des sources actives (« poison ×2 ») sur la barre de vie / au
  dessus de la cible.
- **Unifier « Dans le dos ! »** (2D) et « DE DOS ! » (ISO) : même libellé, même instant.
- **Salvo multi-cibles en ISO** : reprendre `_salvo_next` de la 2D (enchaînement à 60 ms) pour que
  les zones se lisent comme un balayage unique.

## C — Effets et décors
- **Décals de terrain persistants** : les `SpellFx.GroundMark` durent ~1,6 s ; quand le sort pose
  un terrain jouable ([terrain brule] / [terrain glace]), le décal au sol doit durer autant que la
  règle et correspondre à la case `TERRAIN_TILES` affichée — aujourd'hui règle et décor sont deux
  mondes.
- Vérifier le hit-stop des coups lourds/fatals dans les deux vues (déjà présent : 2D
  `GridManager._hit_stop`, ISO `IsoSpellVfx.hit_stop`).

## Garde-fous
- Aucune valeur de dégât / probabilité modifiée ; recul et coups de caméra sont purement visuels.
- Tout se réduit en qualité Économie (le recul et le marquage de cible restent).

## Vérifications
- `godot --headless --path prototype/zimut -s tests/test_spellfx.gd tests/test_vfx_tactique.gd tests/test_iso_combat.gd tests/test_combat_intensite.gd`
- La chronologie de combat (`combat_trace.py` / export CSV) doit rester alignée : ordre cast →
  impact → son → chiffre inchangé.
