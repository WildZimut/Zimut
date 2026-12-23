# 05 — Combat : sensation des impacts (lancement, réception, effets)

## Objectif
Renforcer la « sensation » des combats dans les deux vues, en s'insérant dans la **phase 5.8**
(présentation) et sans toucher aux règles ni aux six héros 3D gelés. Validé en bloc par Charlie.

## À réutiliser avant tout (règle du README)
- Matrice #648 (786 contextes / 32 familles), chronologies #645/#651, inventaire critique #647,
  `docs/zimut2/phase5/phase5_8_2.md` (R2.1–R2.8) et `phase5_8_3.md` (pilote original).
- Ne pas refaire les traces ; rythme nouveau arbitré avec 5.8.2/5.8.3.

## A — Lancement
- **Anticipation de la cible** : marquer la cible (surbrillance) pendant l'animation de cast du
  héros ; les télégraphes de zone existent (chantier `02`), il reste le cas mono-cible.
- **Cast générique des ennemis** : `SpellFx.cast_profile()` ne s'applique qu'aux héros
  (`entity_type == "Player"`, vérifié `SpellFx.gd:49`). Ajouter un profil générique par élément
  pour ennemis/boss (montée + halo + charge) pour qu'aucun lanceur ne frappe « à froid ».

## B — Réception (parité 2D ← ISO)
- **Micro-recul directionnel en 2D** : aucun `knockback` dans `GridManager.gd` (vérifié) ; l'ISO
  en a un (`IsoGridView._knockback`, amplitude selon `hit_weight` et crit). Ajouter le recul
  visuel 2D (la case ne change pas), direction attaquant → cible.
- **Sons d'impact par élément** : dupliquer le principe de `STYLE_SFX` pour les impacts
  (feu, gel, foudre, poison…) — sons synthétisés dans `Sfx.gd`.
- **DoT** : compteur visible des sources actives (« poison ×2 ») au-dessus de la cible — à
  articuler avec le réglage récent du poison 4 PA (#639) et les anomalies A01/A11.
- **Unifier « Dans le dos ! »** (2D) / « DE DOS ! » (ISO) : même libellé, même instant.
- **Salvo multi-cibles en ISO** : reprendre l'enchaînement à 60 ms de la 2D (`_salvo_next`) —
  vérifier d'abord ce que la chronologie #651 a déjà réglé (salves).

## C — Effets et décors
- **Décals ↔ terrains** : les traces au sol (`GroundMark`, ~1,6 s) doivent durer autant que la
  règle quand un terrain jouable est posé (glace/brûlé) et correspondre à la case affichée.
- Hit-stop existant dans les deux vues : ne pas créer de doublon (rappel du dernier audit).

## Garde-fous
- Moteur de combat = autorité des résultats ; tout ici est visuel/sonore.
- Code couleur `BoardColors.gd` inchangé ; rien ne masque cases, cibles, barres de vie.
- Réduit en Économie ; validation sur Android selon le protocole #646.

## Vérifications
- `godot --headless -s tests/test_spellfx.gd tests/test_vfx_tactique.gd tests/test_iso_combat.gd tests/test_combat_intensite.gd`
- Chronologies (#645/#651) : ordre cast → impact → son → chiffre inchangé.
